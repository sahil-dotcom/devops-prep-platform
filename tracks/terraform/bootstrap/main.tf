data "aws_caller_identity" "me" {}

locals {
  account  = data.aws_caller_identity.me.account_id
  arn_tail = "${var.region}:${local.account}"
}

# The Lab role: assumed by the app for each Attempt, at most 1 h per session.
resource "aws_iam_role" "lab" {
  name                 = "tftrack-lab"
  max_session_duration = 3600
  permissions_boundary = aws_iam_policy.lab.arn
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { AWS = "arn:aws:iam::${local.account}:root" }
      Action    = "sts:AssumeRole"
      Condition = {
        # Identity Center role ARNs have a region segment unless the identity source is in us-east-1.
        ArnLike = { "aws:PrincipalArn" = "arn:aws:iam::${local.account}:role/aws-reserved/sso.amazonaws.com/*AWSReservedSSO_${var.sso_permission_set}_*" }
      }
    }]
  })
}

# Also the role's permissions boundary, so nothing attached later can widen it.
# Lab resources are scoped by name: every Lab names its resources tftrack-*.
resource "aws_iam_policy" "lab" {
  name = "tftrack-lab"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "LabResourcesByName"
        Effect = "Allow"
        Action = ["s3:*", "sqs:*", "sns:*", "dynamodb:*", "ssm:*"]
        Resource = [
          "arn:aws:s3:::tftrack-*",
          "arn:aws:sqs:${local.arn_tail}:tftrack-*",
          "arn:aws:sns:${local.arn_tail}:tftrack-*",
          "arn:aws:dynamodb:${local.arn_tail}:table/tftrack-*",
          "arn:aws:ssm:${local.arn_tail}:parameter/tftrack*",
        ]
      },
      {
        Sid    = "ListsAndIdentity"
        Effect = "Allow"
        Action = [
          "sts:GetCallerIdentity",
          "tag:GetResources",
          "s3:ListAllMyBuckets",
          "sqs:ListQueues",
          "sns:ListTopics",
          "dynamodb:ListTables",
          "ssm:DescribeParameters",
        ]
        Resource = "*"
      },
      {
        # SecureString parameters use the AWS managed key aws/ssm, only through SSM.
        Sid       = "SsmDefaultKeyViaSsm"
        Effect    = "Allow"
        Action    = ["kms:Decrypt", "kms:Encrypt", "kms:GenerateDataKey"]
        Resource  = "*"
        Condition = { StringEquals = { "kms:ViaService" = "ssm.${var.region}.amazonaws.com" } }
      },
      {
        Sid       = "DenyOtherRegions"
        Effect    = "Deny"
        NotAction = ["iam:*", "sts:*", "s3:ListAllMyBuckets"]
        Resource  = "*"
        Condition = { StringNotEquals = { "aws:RequestedRegion" = var.region } }
      },
      {
        Sid    = "ProtectStateBucket"
        Effect = "Deny"
        Action = [
          "s3:DeleteBucket",
          "s3:DeleteBucketPolicy",
          "s3:PutBucketPolicy",
          "s3:PutBucketVersioning",
          "s3:PutBucketPublicAccessBlock",
          "s3:PutLifecycleConfiguration",
        ]
        Resource = aws_s3_bucket.state.arn
      },
    ]
  })
}

resource "aws_iam_role_policy_attachment" "lab" {
  role       = aws_iam_role.lab.name
  policy_arn = aws_iam_policy.lab.arn
}

# Lab state: one key per Attempt under attempts/. Versioned so a bad write can be rolled back.
resource "aws_s3_bucket" "state" {
  bucket = "tftrack-state-${local.account}-${var.region}"
}

resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id
  versioning_configuration { status = "Enabled" }
}

resource "aws_s3_bucket_public_access_block" "state" {
  bucket                  = aws_s3_bucket.state.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# No bucket in the sandbox account can be made public, whatever a Lab does.
resource "aws_s3_account_public_access_block" "all" {
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Budget: email at 80% actual and 100% forecast; at 100% actual the Lab role is denied everything.
resource "aws_budgets_budget" "lab" {
  name         = "tftrack-lab"
  budget_type  = "COST"
  limit_amount = tostring(var.budget_limit_usd)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 80
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.budget_email]
  }
  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "FORECASTED"
    subscriber_email_addresses = [var.budget_email]
  }
}

resource "aws_iam_policy" "lab_deny_all" {
  name = "tftrack-lab-deny-all"
  policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Sid = "BudgetExceeded", Effect = "Deny", Action = "*", Resource = "*" }]
  })
}

# The role AWS Budgets assumes to attach the deny policy, and nothing else.
resource "aws_iam_role" "budget_action" {
  name = "tftrack-budget-action"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "budgets.amazonaws.com" }
      Action    = "sts:AssumeRole"
      Condition = {
        ArnLike      = { "aws:SourceArn" = "arn:aws:budgets::${local.account}:budget/*" }
        StringEquals = { "aws:SourceAccount" = local.account }
      }
    }]
  })
}

resource "aws_iam_role_policy" "budget_action" {
  name = "attach-deny-to-lab-role"
  role = aws_iam_role.budget_action.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = ["iam:AttachRolePolicy", "iam:DetachRolePolicy"]
      Resource  = aws_iam_role.lab.arn
      Condition = { ArnEquals = { "iam:PolicyARN" = aws_iam_policy.lab_deny_all.arn } }
    }]
  })
}

resource "aws_budgets_budget_action" "deny_lab" {
  budget_name        = aws_budgets_budget.lab.name
  action_type        = "APPLY_IAM_POLICY"
  approval_model     = "AUTOMATIC"
  notification_type  = "ACTUAL"
  execution_role_arn = aws_iam_role.budget_action.arn

  action_threshold {
    action_threshold_type  = "PERCENTAGE"
    action_threshold_value = 100
  }

  definition {
    iam_action_definition {
      policy_arn = aws_iam_policy.lab_deny_all.arn
      roles      = [aws_iam_role.lab.name]
    }
  }

  subscriber {
    address           = var.budget_email
    subscription_type = "EMAIL"
  }
}
