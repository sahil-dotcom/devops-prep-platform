import { AssumeRoleCommand, GetCallerIdentityCommand, STSClient } from '@aws-sdk/client-sts'
import { fromIni } from '@aws-sdk/credential-providers'

/** The Track whose Attempts get AWS credentials (ADR 0003). Chosen in code by Track id, like OWN_IMAGE. */
export const AWS_TRACK = 'terraform'

export type AwsCredentials = { accessKeyId: string; secretAccessKey: string; sessionToken: string }
/** Lab-role credentials for one session name, and the account GetCallerIdentity reports for them. Tests pass a fake. */
export type AssumeRole = (sessionName: string) => Promise<{ credentials: AwsCredentials; account: string }>
/** The `.env` keys (bootstrap outputs, not secrets) and the AssumeRole step. */
export type AwsConfig = { profile: string; accountId: string; region: string; assumeRole: AssumeRole }
/** The state bucket's name, derived, not configured: the bootstrap does not create it, the Terraform Track page's buttons do. */
export const stateBucket = (aws: AwsConfig) => `tftrack-state-${aws.accountId}-${aws.region}`

/** A refusal the Learner can fix: the API answers 409 with the message. */
export class Refused extends Error {}
/** Why a stateBucket Lab does not open (409), and why self-test skips it. */
export const NO_STATE_BUCKET = 'Create the state bucket on the Terraform Track page first'

/** The real AssumeRole: the base profile from the read-only ~/.aws (an IAM Identity Center session), then the Lab role for 1 h. */
export function stsAssumeRole({ profile, roleArn, region }: { profile: string; roleArn: string; region: string }): AssumeRole {
  // One client for the app's life, so the SDK keeps (and refreshes) the base credentials in memory.
  const base = new STSClient({ region, credentials: fromIni({ profile }) })
  return async (sessionName) => {
    const { Credentials: c } = await base.send(new AssumeRoleCommand({ RoleArn: roleArn, RoleSessionName: sessionName, DurationSeconds: 3600 }))
    const credentials = { accessKeyId: c!.AccessKeyId!, secretAccessKey: c!.SecretAccessKey!, sessionToken: c!.SessionToken! }
    const { Account } = await new STSClient({ region, credentials }).send(new GetCallerIdentityCommand({}))
    return { credentials, account: Account! }
  }
}

/** AssumeRole for one AttemptId, refused unless the role is in the sandbox account and the base sign-in works. */
export async function labCredentials(aws: AwsConfig | undefined, attemptId: string) {
  if (!aws) throw new Refused('The Terraform Track needs AWS: follow "Terraform Track setup" in the README, then restart the app.')
  let r: Awaited<ReturnType<AssumeRole>>
  try { r = await aws.assumeRole(`attempt-${attemptId}`) } catch (e) {
    const err = e as Error
    // The SDK's credential and SSO token providers fail this way when the Identity Center session expired or was never started.
    if (err.name === 'CredentialsProviderError' || err.name === 'TokenProviderError')
      throw new Refused(`Your AWS sign-in has expired: run \`aws sso login --profile ${aws.profile}\` on this machine, then try again. (${err.message})`)
    throw new Refused(`Could not get AWS credentials for the Lab role: ${err.message}`)
  }
  if (r.account !== aws.accountId)
    throw new Refused(`Refused: the Lab role is in AWS account ${r.account}, not the sandbox account ${aws.accountId} set as TFTRACK_ACCOUNT_ID in .env.`)
  return r.credentials
}

/** The per-Attempt environment of every exec; scripts also get TF_IN_AUTOMATION=1. */
export type EnvKind = 'script' | 'terminal'
export const labEnv = (aws: AwsConfig, attemptId: string, kind: EnvKind) => [
  `AWS_REGION=${aws.region}`, `TF_VAR_attempt=${attemptId}`, `TF_VAR_account_id=${aws.accountId}`, `TF_VAR_state_bucket=${stateBucket(aws)}`,
  `TF_AWS_DEFAULT_TAGS_Track=${AWS_TRACK}`, `TF_AWS_DEFAULT_TAGS_AttemptId=${attemptId}`, ...(kind === 'script' ? ['TF_IN_AUTOMATION=1'] : []),
]

/** The shared credentials file the AWS CLI and the Terraform AWS provider read. */
export const credentialsFile = (c: AwsCredentials) =>
  `[default]\naws_access_key_id = ${c.accessKeyId}\naws_secret_access_key = ${c.secretAccessKey}\naws_session_token = ${c.sessionToken}\n`

/** The Terraform Track's AWS settings from .env (README, "Terraform Track setup"), or undefined when they are not set. */
export function awsFromEnv({ AWS_PROFILE: profile, TFTRACK_ACCOUNT_ID: accountId, TFTRACK_REGION: region, TFTRACK_ROLE_ARN: roleArn }: NodeJS.ProcessEnv): AwsConfig | undefined {
  if (!profile || !accountId || !roleArn) return undefined
  region ||= 'us-east-1'
  return { profile, accountId, region, assumeRole: stsAssumeRole({ profile, roleArn, region }) }
}
