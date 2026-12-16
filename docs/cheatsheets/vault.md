# Vault cheatsheet

Covers every command in the HashiCorp Vault CLI docs (developer.hashicorp.com/vault/docs/commands, docs version v2.x). Vault isn't installed in this workspace, so these were taken from the docs, not from `vault -h`. `(ENT)` = Vault Enterprise only.

`<p>` = path · `<m>` = mount name · Exit codes: `0` ok, `1` local error (bad flags), `2` server error.

---

## 1. Connect and log in

```bash
export VAULT_ADDR=https://vault.example.com:8200 # server URL (default https://127.0.0.1:8200)
export VAULT_NAMESPACE=team-a                   # namespace (ENT / HCP)
vault status                                    # sealed?, HA mode, version (exit 2 = sealed)
vault login                                     # log in with a token (prompts)
vault login -method=userpass username=alice     # log in with another auth method
vault login -method=oidc                        # browser SSO login
vault login -method=aws role=dev                # log in with AWS IAM credentials
vault login -path=ldap-corp -method=ldap username=bob   # auth method mounted at a custom path
vault login -token-only -method=userpass username=ci    # print token only, don't save it
vault login -no-store                           # don't save token to ~/.vault-token
vault print token                               # print the token the CLI is using
vault version                                   # CLI version
vault version-history                           # Vault versions this cluster has run
vault -autocomplete-install                     # shell tab completion
vault <cmd> -h                                  # help for any command
vault path-help <p>                             # docs for an API path, e.g. secret/
```

## 2. Generic read / write (any secrets engine path)

```bash
vault read <p>                                  # read data at a path
vault read -field=password database/creds/app   # print one field only
vault read -format=json <p>                     # json | yaml | table
vault write <p> key=value key2=@file.txt        # write data (@ reads value from a file)
vault write -f <p>                              # write with no data (trigger an action)
vault patch <p> key=value                       # update some fields only
vault list <p>                                  # list keys under a path
vault delete <p>                                # delete data at a path
vault unwrap [<wrapping-token>]                 # read a response-wrapped secret
vault read -wrap-ttl=5m <p>                     # return a single-use wrapping token instead
```

## 3. KV secrets (v1 and v2)

```bash
vault kv put -mount=secret app/db user=admin pass=s3cret  # create a new version
vault kv get -mount=secret app/db               # read latest version
vault kv get -mount=secret -version=2 app/db    # read a specific version
vault kv get -mount=secret -field=pass app/db   # one field only
vault kv patch -mount=secret app/db pass=new    # change some fields, keep the rest
vault kv list -mount=secret app/                # list keys
vault kv delete -mount=secret app/db            # soft delete latest version (recoverable)
vault kv undelete -mount=secret -versions=3 app/db  # restore soft-deleted versions
vault kv destroy -mount=secret -versions=1,2 app/db # permanently delete versions
vault kv rollback -mount=secret -version=2 app/db   # make an old version the latest
vault kv metadata get -mount=secret app/db      # versions, created/deleted times
vault kv metadata put -mount=secret -max-versions=5 app/db  # version limit, CAS, custom metadata
vault kv metadata patch -mount=secret -custom-metadata=owner=ops app/db  # update metadata fields
vault kv metadata delete -mount=secret app/db   # delete all versions and metadata
vault kv enable-versioning secret/              # upgrade a KV v1 mount to v2
```

`vault kv get secret/app/db` (path form) still works but the docs call it deprecated for KV v2. Use `-mount`.

## 4. Secrets engines

```bash
vault secrets list [-detailed]                  # mounted engines
vault secrets enable -path=secret kv-v2         # mount KV v2 at secret/
vault secrets enable database                   # mount at default path (database/)
vault secrets enable -path=aws-dev aws          # same engine at a custom path
vault secrets tune -default-lease-ttl=1h -max-lease-ttl=24h <m>/  # change mount settings
vault secrets move <old>/ <new>/                # move a mount (keeps data)
vault secrets disable <m>/                      # unmount and DELETE all its data
```

## 5. Auth methods

```bash
vault auth list [-detailed]                     # enabled auth methods
vault auth enable userpass                      # enable at userpass/
vault auth enable -path=github-ops github       # enable at a custom path
vault auth tune -default-lease-ttl=8h userpass/ # change settings
vault auth move auth/<old>/ auth/<new>/         # move an auth mount
vault auth disable userpass/                    # disable and revoke its tokens
vault auth help <method>                        # how to log in with a method
vault write auth/userpass/users/alice password=x policies=dev  # create a userpass user
vault write auth/approle/role/ci token_policies=ci              # create an AppRole role
vault read auth/approle/role/ci/role-id                         # AppRole role ID
vault write -f auth/approle/role/ci/secret-id                   # new AppRole secret ID
```

## 6. Policies

```bash
vault policy list                               # all policies
vault policy read dev                           # show a policy
vault policy write dev dev.hcl                  # create or update from a file
vault policy write dev -                        # ...from stdin
vault policy delete dev                         # delete a policy
vault policy fmt dev.hcl                        # format a policy file
vault token capabilities <p>                    # what MY token can do on a path
vault token capabilities <token> <p>            # what another token can do
vault read -output-policy <p>                   # print the policy this command needs
```

Example `dev.hcl`:

```hcl
path "secret/data/app/*" {
  capabilities = ["create", "read", "update", "patch", "delete", "list"]
}
```

## 7. Tokens

```bash
vault token create -policy=dev -ttl=1h          # new child token
vault token create -orphan -policy=dev          # token with no parent (not revoked with parent)
vault token create -period=24h -policy=svc      # periodic token, renewable forever
vault token create -use-limit=1 -policy=dev     # token valid for one use
vault token lookup                              # details of my token
vault token lookup <token>                      # details of another token
vault token lookup -accessor <accessor>         # look up by accessor (no secret needed)
vault token renew [-increment=1h] [<token>]     # extend TTL
vault token revoke <token>                      # revoke token and its children
vault token revoke -self                        # revoke my own token (logout)
vault token revoke -mode=orphan <token>         # revoke only this token, orphan children
vault token capabilities <p>                    # my permissions on a path
```

## 8. Leases (dynamic secrets)

```bash
vault lease lookup <lease-id>                   # TTL and expiry of a lease
vault lease renew [-increment=1h] <lease-id>    # extend a lease
vault lease revoke <lease-id>                   # revoke one lease (credential deleted)
vault lease revoke -prefix database/creds/app   # revoke every lease under a path
vault lease revoke -force -prefix <p>           # drop leases even if backend revoke fails
vault read database/creds/app                   # dynamic DB credentials (new lease)
vault read aws/creds/dev                        # dynamic AWS IAM credentials
```

## 9. PKI (certificates)

```bash
vault secrets enable pki                        # mount the PKI engine
vault write pki/root/generate/internal common_name=example.com ttl=87600h  # create root CA
vault write pki/roles/web allowed_domains=example.com allow_subdomains=true  # issuing rules
vault write pki/issue/web common_name=api.example.com  # issue a certificate (API path)
vault pki issue <parent-issuer> <child-issuer-template>  # create an intermediate CA in one step
vault pki reissue <parent> <existing-issuer> <mount>    # reissue a CA with the same settings
vault pki list-intermediates <issuer>           # intermediates signed by an issuer
vault pki verify-sign <issuer> <issued>         # check one issuer signed another
vault pki health-check <mount>/                 # check a PKI mount for common problems
```

## 10. Transit (encryption as a service)

```bash
vault secrets enable transit                    # mount transit
vault write -f transit/keys/app                 # create an encryption key
vault write transit/encrypt/app plaintext=$(base64 <<< "hi")  # encrypt (returns vault:v1:...)
vault write transit/decrypt/app ciphertext=vault:v1:...       # decrypt (base64 result)
vault write -f transit/keys/app/rotate          # new key version
vault write transit/rewrap/app ciphertext=...   # re-encrypt with latest key version
vault transit import transit/keys/app <key-file>          # import your own key (BYOK)
vault transit import-version transit/keys/app <key-file>  # import a new version of an existing key
vault transit envelope encrypt ...              # envelope-encrypt data
vault transit envelope decrypt ...              # envelope-decrypt data
vault transit envelope header ...               # read an envelope header
vault transform import ...  |  import-version   # import keys into Transform (ENT)
```

## 11. Audit devices

```bash
vault audit list [-detailed]                    # enabled audit devices
vault audit enable file file_path=/var/log/vault_audit.log  # log every request to a file
vault audit enable -path=sys syslog             # log to syslog
vault audit disable file/                       # turn off an audit device
```

If every audit device fails to write, Vault refuses requests. Run at least two in production.

## 12. Operator (cluster admin)

```bash
vault operator init -key-shares=5 -key-threshold=3  # initialize: unseal keys + root token
vault operator init -recovery-shares=5          # with auto-unseal (KMS/HSM): recovery keys
vault operator unseal [<key>]                   # enter one unseal key share
vault operator unseal -reset                    # discard entered key shares
vault operator seal                             # seal (stop serving, keep data)
vault operator step-down                        # make the active node give up leadership
vault operator key-status                       # current encryption key term
vault operator rotate                           # rotate the data encryption key
vault operator rekey -init -key-shares=5 -key-threshold=3  # start new unseal keys
vault operator rekey [<key>]                    # supply old unseal keys to rekey
vault operator rekey -cancel                    # cancel a rekey
vault operator generate-root -init              # start making a new root token
vault operator generate-root [<key>]            # supply unseal keys
vault operator generate-root -decode=<enc> -otp=<otp>  # decode the new root token
vault operator generate-root -cancel            # cancel
vault operator members                          # nodes in the HA cluster
vault operator migrate -config=migrate.hcl      # copy data between storage backends (offline)
vault operator diagnose -config=vault.hcl       # check server config/startup problems
vault operator usage                            # client count report
vault operator utilization                      # product usage report (ENT)
vault operator import ...                       # import secrets from another manager (ENT)
```

### Integrated storage (Raft)

```bash
vault operator raft list-peers                  # cluster members and voter status
vault operator raft join https://leader:8200    # join this node to a cluster
vault operator raft join -non-voter <addr>      # join as non-voter (ENT)
vault operator raft remove-peer <node-id>       # remove a node
vault operator raft snapshot save backup.snap   # back up all data
vault operator raft snapshot restore backup.snap  # restore a backup
vault operator raft snapshot restore -force backup.snap  # restore to a different cluster
vault operator raft snapshot inspect backup.snap  # snapshot details
vault operator raft snapshot load backup.snap   # load for recovery without restoring (ENT)
vault operator raft snapshot unload <id>        # remove a loaded snapshot (ENT)
vault operator raft autopilot state             # health of each node
vault operator raft autopilot get-config        # autopilot settings
vault operator raft autopilot set-config -cleanup-dead-servers=true -min-quorum=3  # change settings
vault recover ...                               # recover secrets from a loaded snapshot (ENT)
```

## 13. Namespaces (ENT / HCP)

```bash
vault namespace list                            # child namespaces
vault namespace create team-a                   # create
vault namespace lookup team-a                   # details
vault namespace patch -custom-metadata=owner=ops team-a  # change custom metadata
vault namespace lock [team-a]                   # block API access (emergency)
vault namespace unlock -unlock-key=<key> [team-a]  # lift a lock
vault namespace delete team-a                   # delete (and everything in it)
vault kv get -ns=team-a -mount=secret app       # run any command in a namespace
```

## 14. Plugins

```bash
vault plugin list [secret|auth|database]        # registered plugins
vault plugin info secret my-plugin              # plugin details
vault plugin register -sha256=<sum> -command=my-plugin secret my-plugin  # add to catalog
vault plugin register -download ...             # download official plugin (ENT)
vault plugin deregister secret my-plugin        # remove from catalog
vault plugin reload -plugin=my-plugin           # reload after upgrading the binary
vault plugin reload-status <reload-id>          # status of a cluster-wide reload
vault plugin runtime register|deregister|info|list  # container runtimes for plugins
```

## 15. Server, agent, proxy, troubleshooting

```bash
vault server -dev                               # in-memory dev server, unsealed, root token printed
vault server -dev -dev-root-token-id=root       # dev server with a fixed root token
vault server -dev -dev-tls                      # dev server with TLS
vault server -config=/etc/vault.d/vault.hcl     # real server
vault agent -config=agent.hcl                   # auto-auth, token caching, secret templates for apps
vault agent generate-config -type=env-template  # starter agent config from your secrets
vault proxy -config=proxy.hcl                   # API proxy with auto-auth and caching
vault monitor -log-level=debug                  # stream server logs
vault debug -duration=5m -output=debug.tar.gz   # collect metrics, pprof, config for support
vault events subscribe kv-v2/data-write         # stream events (ENT)
vault ssh -role=otp -mode=otp user@host         # SSH using the SSH secrets engine
vault hcp connect  |  disconnect                # connect CLI to an HCP Vault cluster
vault license get  |  inspect <file>            # license details (ENT)
vault tpm ...                                   # TPM-backed operations (new in v2.x; see docs)
vault read -output-curl-string <p>              # print the equivalent curl command
```

## 16. Global flags and environment variables

| Flag | Env var | Use |
| ---- | ------- | --- |
| `-address` | `VAULT_ADDR` | Server URL |
| `-namespace` / `-ns` | `VAULT_NAMESPACE` | Namespace |
| (none) | `VAULT_TOKEN` | Token (else `~/.vault-token`) |
| `-ca-cert` / `-ca-path` | `VAULT_CACERT` / `VAULT_CAPATH` | Trust a private CA |
| `-client-cert` / `-client-key` | `VAULT_CLIENT_CERT` / `VAULT_CLIENT_KEY` | mTLS |
| `-tls-skip-verify` | `VAULT_SKIP_VERIFY` | Skip TLS check (dev only) |
| `-tls-server-name` | `VAULT_TLS_SERVER_NAME` | SNI name |
| `-format` | `VAULT_FORMAT` | `table`, `json`, `yaml` |
| `-field` | (none) | Print one field |
| `-wrap-ttl` | `VAULT_WRAP_TTL` | Response wrapping |
| `-agent-address` | `VAULT_AGENT_ADDR` | Send requests via Vault Agent |
| `-header` | (none) | Extra HTTP header |
| `-mfa` | `VAULT_MFA` | MFA credentials (ENT) |
| `-policy-override` | (none) | Override soft-mandatory Sentinel policy |
| `-output-curl-string` | (none) | Print curl, don't run |
| `-output-policy` | (none) | Print required policy, don't run |
| `-non-interactive` | (none) | Never prompt |
| `-disable-redirects` | `VAULT_DISABLE_REDIRECTS` | Don't follow redirects |
| `-log-level` / `-log-format` | `VAULT_LOG_LEVEL` / `VAULT_LOG_FORMAT` | Logging |

Other env vars: `VAULT_CLIENT_TIMEOUT` (default 60s), `VAULT_MAX_RETRIES` (default 2), `VAULT_RATE_LIMIT`, `VAULT_PROXY_ADDR`, `VAULT_SRV_LOOKUP`, `VAULT_CLI_NO_COLOR`, `VAULT_CLUSTER_ADDR`, `VAULT_REDIRECT_ADDR`, `VAULT_LICENSE` / `VAULT_LICENSE_PATH` (ENT), `VAULT_DEV_ROOT_TOKEN_ID`, `VAULT_DEV_LISTEN_ADDRESS`, `VAULT_EXPERIMENTS`.

## 17. Vault with Terraform

```hcl
provider "vault" {}                             # reads VAULT_ADDR / VAULT_TOKEN from env

# Read a secret without saving it in state (Terraform 1.10+ ephemeral resource)
ephemeral "vault_kv_secret_v2" "db" {
  mount = "secret"
  name  = "app/db"
}

# Older way: data source (value IS stored in state)
data "vault_kv_secret_v2" "db" {
  mount = "secret"
  name  = "app/db"
}

# Short-lived AWS creds for the AWS provider
data "vault_aws_access_credentials" "creds" {
  backend = "aws"
  role    = "deploy"
}

# Manage Vault itself as code
resource "vault_mount" "kv" {
  path = "secret"
  type = "kv-v2"
}
resource "vault_policy" "dev" {
  name   = "dev"
  policy = file("dev.hcl")
}
resource "vault_auth_backend" "approle" {
  type = "approle"
}
```

```bash
export VAULT_ADDR=... VAULT_TOKEN=$(vault print token)  # give Terraform the CLI's login
terraform plan                                  # vault provider reads secrets at plan time
export TF_VAR_db_pass=$(vault kv get -mount=secret -field=pass app/db)  # pass a secret as a variable
```

Rule of thumb: prefer `ephemeral` resources or write-only attributes so secrets never land in `terraform.tfstate`. Anything read through a `data` source ends up in state in plain text.

## Interview quick answers

- **Seal / unseal:** data is encrypted by a key that is itself locked by the root key. Unsealing rebuilds the root key from key shares (Shamir) or from a cloud KMS (auto-unseal).
- **Static vs dynamic secrets:** KV stores fixed values. Dynamic engines (database, AWS) create credentials on request with a lease, then delete them when it expires.
- **Lease:** the TTL attached to a secret or token. Renew it to extend it; revoke it to kill the credential early.
- **Token types:** service tokens (renewable, have children) vs batch tokens (lightweight, not renewable). Orphan tokens aren't revoked with their parent. Periodic tokens renew forever.
- **AppRole:** machine login with role_id (like a username) + secret_id (like a password, short-lived).
- **Policies:** deny by default; path rules grant capabilities. `deny` always wins.
- **Response wrapping:** hands a secret over as a single-use token, so the secret isn't exposed in transit or logs.
- **Root token:** use only for initial setup, then revoke; make a new one with `operator generate-root` if needed.
- **KV v2 paths:** the CLI hides it, but the API path is `secret/data/...` (data) and `secret/metadata/...` (versions). Policies must use those.
