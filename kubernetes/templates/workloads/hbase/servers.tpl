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

{{- if index .Values.components "hbase" }}
{{- range $service := list "master" "regionserver" }}
  {{- $labels := dict "component" "hbase" "service" $service "tier" "backend" }}
---
{{ include "zookage.baseResource" (list $ (printf "base/hbase/%s/service.yaml" $service) $labels) }}
  {{- $resource := $.Files.Get (printf "base/hbase/%s/statefulset.yaml" $service) | fromYaml }}
  {{- $pod := $resource.spec.template.spec }}
  {{- if include "zookage.feature" (list $ "authn-hbase") }}
    {{- include "zookage.prependWait" (list $pod "wait-for-dns" "wait-for-dns") }}
    {{- include "zookage.prependWait" (list $pod "wait-for-kdc" "wait-for-rollout" "deployment/kerberos-kdc") }}
  {{- end }}
  {{- if include "zookage.feature" (list $ "authz-hbase") }}
    {{- $server := first $pod.containers }}
    {{- include "zookage.prependWait" (list $pod "wait-for-ranger-setup" "wait-for-job" "ranger-policies") }}
    {{- include "zookage.mountRangerPlugin" (list $pod (list $server)) }}
{{/* Keep Ranger and Jersey providers in the same class loader. */}}
    {{- range $server.env }}
      {{- if eq .name "HBASE_CLASSPATH" }}
        {{- $_ := set . "value" (printf "%s:/opt/ranger/ranger-hbase-plugin/lib/ranger-hbase-plugin-impl/*:/opt/ranger/ranger-hbase-plugin/lib/*" .value) }}
      {{- end }}
    {{- end }}
  {{- end }}
---
{{ include "zookage.resource" (list $ $resource $labels) }}
{{- end }}
{{- end }}
