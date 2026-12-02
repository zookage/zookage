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

{{- if index .Values.components "ranger" }}
{{- $labels := dict "component" "ranger" "service" "admin" "tier" "backend" }}
{{- $resource := .Files.Get "base/ranger/admin/deployment.yaml" | fromYaml }}
{{- $pod := $resource.spec.template.spec }}
{{- if include "zookage.feature" (list $ "authn-ranger") }}
  {{- include "zookage.prependWait" (list $pod "wait-for-kdc" "wait-for-rollout" "deployment/kerberos-kdc") }}
  {{- $admin := first $pod.containers }}
  {{- $java := list
      "-Dhadoop.security.authentication=kerberos"
      "-Dranger.admin.kerberos.principal=rangeradmin/ranger-admin@ZOOKAGE.LOCAL"
      "-Dranger.admin.kerberos.keytab=/run/secrets/zookage/ranger/ranger.keytab"
      "-Dranger.spnego.kerberos.principal=HTTP/ranger-admin.zookage.svc.cluster.local@ZOOKAGE.LOCAL"
      "-Dranger.spnego.kerberos.keytab=/run/secrets/zookage/ranger/ranger.keytab"
      "-Dranger.lookup.kerberos.principal=rangerlookup/ranger-admin.zookage.svc.cluster.local@ZOOKAGE.LOCAL"
      "-Dranger.lookup.kerberos.keytab=/run/secrets/zookage/ranger/ranger.keytab" | join " " }}
  {{- $env := list (dict "name" "JAVA_TOOL_OPTIONS" "value" $java) }}
  {{- range $admin.env }}
    {{- if ne .name "JAVA_TOOL_OPTIONS" }}
      {{- $env = append $env . }}
    {{- end }}
  {{- end }}
  {{- $_ := set $admin "env" $env }}
{{- end }}
---
{{ include "zookage.resource" (list $ $resource $labels) }}
---
{{ include "zookage.baseResource" (list $ "base/ranger/admin/service.yaml" $labels) }}
{{- end }}
