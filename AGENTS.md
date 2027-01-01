# AGENTS.md

## Purpose
This document defines how AI coding agents should be used safely and consistently in this repository, covering both contributor workflows and end-user agent usage.

## Working Principles
- Keep changes minimal and scoped to the request.
- Prefer repository scripts and established conventions over custom workflows.
- Do not run destructive git/history actions unless explicitly requested.
- Preserve existing style and license-header expectations.
- Write PR titles and descriptions around the final diff: explain the problem, resulting changes, and relevant validation. Omit unchanged behavior, abandoned approaches, reverted intermediate changes, and conversation history unless they are necessary to explain a reviewer-relevant tradeoff.

## Guidance for Repository Users
- Select services and their `authentication`, `authorization`, `ha`, and `llap` settings in `kubernetes/values.yaml`. A service that another one needs starts even if it is not enabled, and combinations that cannot work are rejected with a message.
- Run `./bin/up` to spin up a Hadoop cluster; it renders the Helm chart in `kubernetes/` and passes the manifest to `kubectl apply`. Helm runs in a Docker container, so it does not need to be installed. To keep a selection in another file, run `./bin/up <values file>`; it overrides `kubernetes/values.yaml`.
- Run `./bin/down` to shut down the cluster
- Run `./bin/kubectl <args...>` to run `kubectl` in the `zookage` namespace
- Run `./bin/helm <args...>` to run `helm` on the chart, for example `./bin/helm template zookage .` to print the manifest
- Run `./bin/logs [<pod name>]` to tail logs from all pods or a specific pod
- Run `./bin/ssh [<pod name>] [<container name>]` to log in to a container (defaults to `client-node-0`)
- To enable optional client tools in `client-node-0`, set the corresponding `services.client.tools.<component>` in `kubernetes/values.yaml` to `true` and run `./bin/up`. Client distributions and configuration mounts are selected independently from the services.

## Guidance for Developers
- `kubernetes/` is a Helm chart. `templates/_context.tpl` holds the dependencies between services, the rejected combinations, and the values that the templates in `kubernetes/config` receive. `templates/_config.tpl` lists the files of each ConfigMap and Secret. When a Pod starts using another ConfigMap or Secret, add it to its `zookage.checksum` list.
- Primary quality gate: `./test/lint.sh`
- In all log-checking tests (including `test/integration/container_error.sh`, `container_warn.sh`, `mr_log.sh`, `spark_log.sh`, and `tez_log.sh`), write error and warning exclusions only as simple, line-by-line string or regular-expression matches using `grep -v`, `grep -vF`, or `grep -Ev`. Write each exclusion directly in the `grep` chain and apply it regardless of the authentication profile; do not collect patterns in variables. Do not use stateful `awk` filters, occurrence counts, or multiline/stack-trace matching.
- Focused lint checks (same tools as `./test/lint.sh`): `./test/hadolint.sh`, `./test/shellcheck.sh`, `./test/yamllint.sh`, `./test/helmlint.sh`, `./test/license.sh`
- `./test/yamllint.sh` skips `kubernetes/templates`, which is not valid YAML before rendering. `./test/helmlint.sh` runs yamllint on the manifests rendered with the default values and with each `test/kubernetes/*.yaml`.
- To run the console module formatting checks and tests: `mvn -f console/pom.xml test`
- To auto-fix license headers: `./test/licensefix.sh`
- To configure local Docker image builds, copy `docker/sample-build.env` to `docker/build.env` and adjust source directories and the output image name prefix. Shared base-image pins are in `docker/images.env`; build scripts load them after `docker/build.env`, so old image pins in existing local copies do not override updates.
- To refresh the SHA256 digests for the tags in `docker/images.env`, run `./docker/update-image-digests.sh [IMAGE_VARIABLE ...]`; omit variables to refresh all images. Use `--dry-run` to preview changes.
- To build a Docker image, run the matching `docker/build-<component>.sh` script (for example, `docker/build-console.sh` or `docker/build-hadoop.sh`).
- Before dependency bumps, run `./.agents/skills/update-dependencies/scripts/find_dependency_refs.sh [pattern]` to find repo-local pins and mirrored consumers.
- Integration test suite on the current Kubernetes profile: `./test/integration.sh`. For an already running auth profile, set `ZOOKAGE_AUTH_TEST=1` to initialize the client Kerberos ticket and run auth checks. Set `ZOOKAGE_LLAP_TEST=1` to run the focused LLAP suite; combine both flags for `llap-auth`.
- To switch Kubernetes profile and run the integration suite: `./test/integration.sh [all|auth|ha|llap|llap-auth]` (restarts the cluster with `test/kubernetes/<name>.yaml`, which sets every service explicitly and takes the images from `kubernetes/values.yaml`). The profile argument sets the test flags automatically. Use `llap-auth` to exercise LLAP with Kerberos and the same focused tests as `llap`.
- For full pre-merge validation across every checked-in Kubernetes profile, use `./.agents/skills/final-validation/scripts/run_all_variants.sh` (`--start-at <variant>`, `--list`, `--dry-run`, `--continue-on-failure`, and `--no-restore-cluster` are available). `--start-at <variant>` starts with that profile and wraps around through every profile once.
- To run an individual integration check directly: `./test/integration/<name>.sh` (for example, `./test/integration/hdfs_permissions.sh`, `./test/integration/web.sh`, `./test/integration/spark_sql.sh`, or `./test/integration/container_warn.sh`)
- Before running individual integration checks on the `auth` or `llap-auth` profile, initialize the client ticket with `./test/integration/run.sh kinit -kt /run/secrets/zookage/client/client.keytab zookage@ZOOKAGE.LOCAL`. Select auth-specific checks with `ZOOKAGE_AUTH_TEST=1`, for example `ZOOKAGE_AUTH_TEST=1 ./test/integration/web.sh` or `ZOOKAGE_AUTH_TEST=1 ./test/integration/zookeeper.sh`.
- To execute a one-off command in `client-node-0` during integration/debugging: `./test/integration/run.sh <args...>`
- S3-backed coverage is embedded in the MR, Spark, Spark SQL, Hive on Tez, Ozone, and Trino integration checks through `test/integration/s3.sh`; run the relevant subsystem check rather than treating it as a standalone suite.
- To inspect or regenerate checked-in JCEKS secrets, use `./test/jceks show <jceks-file>` or `./test/jceks create <jceks-file>`; `create` reads key-value pairs from `<jceks-file>.properties`. After editing a properties file, regenerate its matching `.jceks` for deployment. The helper uses the Hadoop image configured in `kubernetes/values.yaml`.
- After changing Ranger Kerberos principals or passwords in `kubernetes/config/openldap/bootstrap.ldif`, run `./docker/generate-keytabs.sh` to regenerate `kubernetes/secret/ranger/ranger.keytab`.
- To regenerate checked-in Kerberos keytabs after updating LDAP principals, run `./docker/generate-keytabs.sh [service ...]`; omit arguments to regenerate `client` and every service OU listed under `ou=kerberos` in `bootstrap.ldif`. When adding a client test user to `bootstrap.ldif`, also update the script's `client` DN pattern and run `./docker/generate-keytabs.sh client`.
- The shared development CA key and public trust files are checked in. The signing key in `docker/tls/zookage-ca.jks` must not be deployed to Kubernetes.
- To issue or reissue a service certificate using the existing CA, run `./docker/generate-tls.sh <service> [SAN]`. When SAN is omitted, it reads `docker/tls/<service>.san`; for HDFS, run `./docker/generate-tls.sh hdfs`. Service issuance preserves the shared CA and truststore.
