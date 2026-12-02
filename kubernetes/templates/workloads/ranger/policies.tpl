# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

{{- define "zookage.ranger.policyScript" -}}
set -euo pipefail
kinit -kt /run/secrets/zookage/ranger/ranger.keytab admin/ranger-admin@ZOOKAGE.LOCAL

ranger_curl() {
  curl --fail --negotiate -u : "$@"
}

# Service creation also creates users; wait for LDAP sync to avoid duplicate inserts.
for user in hbase hdfs hive mapred ozone spark tez trino yarn zookage; do
  until ranger_curl \
    "http://ranger-admin:6080/service/public/v2/api/roles/user/${user}"; do
    sleep 1
  done
done

for conf in /etc/ranger/conf/ranger-service-*.json; do
  echo "Applying $conf"
  ranger_curl \
   -X POST \
   -H "Content-Type: application/json" \
   -d @"$conf" \
   "http://ranger-admin:6080/service/public/v2/api/service"
done

for conf in /etc//ranger/conf/ranger-role-*.json; do
  echo "Applying $conf"
  ranger_curl \
   -X POST \
   -H "Content-Type: application/json" \
   -d @"$conf" \
   "http://ranger-admin:6080/service/public/v2/api/roles"
done

echo "Applying policies"
ranger_curl \
 -X POST \
 -H "Content-Type: multipart/form-data" \
 -F "file=@/etc//ranger/conf/ranger-policies.json" \
 "http://ranger-admin:6080/service/plugins/policies/importPoliciesFromFile?isOverride=true"
{{ end }}

{{- if index .Values.components "ranger" }}
{{- $labels := dict "component" "ranger" "service" "services" "tier" "job" }}
{{- $resource := .Files.Get "base/ranger/policies/job.yaml" | fromYaml }}
{{- $pod := $resource.spec.template.spec }}
{{- if include "zookage.feature" (list $ "authn-ranger") }}
  {{- include "zookage.prependWait" (list $pod "wait-for-kdc" "wait-for-rollout" "deployment/kerberos-kdc") }}
  {{- $_ := set (first $pod.containers) "args" (list "-c" (include "zookage.ranger.policyScript" .)) }}
{{- end }}
---
{{ include "zookage.resource" (list $ $resource $labels) }}
{{- end }}
