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

{{- if index .Values.components "tez" }}
{{- $labels := dict "component" "tez" "service" "deploy" "tier" "job" }}
{{- $resource := .Files.Get "base/tez/deploy/job.yaml" | fromYaml }}
{{- $pod := $resource.spec.template.spec }}
{{- if include "zookage.feature" (list $ "authn-tez") }}
  {{- include "zookage.prependWait" (list $pod "wait-for-kdc" "wait-for-rollout" "deployment/kerberos-kdc") }}
  {{- $upload := first $pod.containers }}
  {{- $principal := dict "name" "KRB5PRINCIPAL" "value" "tez/tez-deploy@ZOOKAGE.LOCAL" }}
  {{- $keytab := dict "name" "KRB5KEYTAB" "value" "/run/secrets/zookage/tez/tez.keytab" }}
  {{- $_ := set $upload "env" (concat (list $principal $keytab) $upload.env) }}
{{- end }}
---
{{ include "zookage.resource" (list $ $resource $labels) }}
{{- end }}
