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

{{- if index .Values.components "trino" }}
{{- $labels := dict "component" "trino" "service" "coordinator" "tier" "backend" }}
{{- $resource := .Files.Get "base/trino/coordinator/service.yaml" | fromYaml }}
{{- if include "zookage.feature" (list $ "authn-trino") }}
  {{- $_ := set $resource.spec "ports" (prepend $resource.spec.ports (dict "name" "https" "port" 8443)) }}
{{- end }}
---
{{ include "zookage.resource" (list $ $resource $labels) }}
{{- $resource := .Files.Get "base/trino/coordinator/statefulset.yaml" | fromYaml }}
{{- $pod := $resource.spec.template.spec }}
{{- if include "zookage.feature" (list $ "authn-trino") }}
  {{- include "zookage.prependWait" (list $pod "wait-for-kdc" "wait-for-rollout" "deployment/kerberos-kdc") }}
  {{- $coordinator := first $pod.containers }}
  {{- $mount := dict "name" "trino-secret" "mountPath" "/run/secrets/zookage/trino" }}
  {{- $_ := set $coordinator "volumeMounts" (prepend $coordinator.volumeMounts $mount) }}
  {{- $volume := dict "name" "trino-secret" "secret" (dict "secretName" "trino-secret") }}
  {{- $_ = set $pod "volumes" (prepend $pod.volumes $volume) }}
{{- end }}
{{- if include "zookage.feature" (list $ "authz-trino") }}
  {{- include "zookage.prependWait" (list $pod "wait-for-ranger-setup" "wait-for-job" "ranger-policies") }}
{{- end }}
---
{{ include "zookage.resource" (list $ $resource $labels) }}
{{- end }}
