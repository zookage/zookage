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

{{- if index .Values.components "hive-metastore" }}
{{- $labels := dict "component" "hive-metastore" "service" "server" "tier" "backend" }}
---
{{ include "zookage.baseResource" (list $ "base/hive-metastore/server/service.yaml" $labels) }}
{{- $resource := .Files.Get "base/hive-metastore/server/statefulset.yaml" | fromYaml }}
{{- $pod := $resource.spec.template.spec }}
{{- $server := first $pod.containers }}
{{- if include "zookage.feature" (list $ "authn-hive-metastore") }}
  {{- include "zookage.prependWait" (list $pod "wait-for-kdc" "wait-for-rollout" "deployment/kerberos-kdc") }}
  {{- include "zookage.prependWait" (list $pod "wait-for-keycloak" "wait-for-rollout" "deployment/keycloak-server") }}
  {{- $principal := dict "name" "KRB5PRINCIPAL" "value" "hive/hive-metastore-server.zookage.svc.cluster.local@ZOOKAGE.LOCAL" }}
  {{- $keytab := dict "name" "KRB5KEYTAB" "value" "/run/secrets/zookage/hive/hive.keytab" }}
  {{- $env := list $principal $keytab }}
  {{- $_ := set $server "env" (concat $env (default list $server.env)) }}
  {{- range $pod.initContainers }}
    {{- if eq .name "init-schema" }}
      {{- $_ = set . "env" (concat $env (default list .env)) }}
    {{- end }}
  {{- end }}
{{- end }}
{{- if include "zookage.feature" (list $ "authz-hive-metastore") }}
  {{- include "zookage.mountRangerPlugin" (list $pod (list $server)) }}
  {{- $classpath := dict "name" "METASTORE_CLASSPATH" "value" "$(METASTORE_CONF_DIR):/opt/ranger/ranger-hive-plugin/lib/*" }}
  {{- $_ := set $server "env" (prepend (default list $server.env) $classpath) }}
{{- end }}
---
{{ include "zookage.resource" (list $ $resource $labels) }}
{{- end }}
