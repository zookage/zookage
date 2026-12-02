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
{{- $labels := dict "component" "tez" "service" "tez" "tier" "backend" }}
{{- $resource := .Files.Get "base/tez/ui/deployment.yaml" | fromYaml }}
{{- $pod := $resource.spec.template.spec }}
{{- if include "zookage.feature" (list $ "authn-tez") }}
  {{- include "zookage.prependWait" (list $pod "wait-for-kdc" "wait-for-rollout" "deployment/kerberos-kdc") }}
  {{- $java := list "-Djava.security.auth.login.config=/usr/local/tomcat/conf/Catalina/localhost/auth/jaas.conf"
                    "-Djava.security.krb5.conf=/etc/krb5.conf" | join " " }}
  {{- $_ := set (first $pod.containers) "env" (list (dict "name" "CATALINA_OPTS" "value" $java)) }}
  {{- $others := list }}
  {{- $context := dict }}
  {{- range $pod.volumes }}
    {{- if eq .name "tez-ui-context-conf" }}
      {{- $context = . }}
      {{- $jaas := dict "key" "jaas.conf" "path" "auth/jaas.conf" }}
      {{- $web := dict "key" "web.xml" "path" "auth/web.xml" }}
      {{- $_ = set .configMap "items" (concat .configMap.items (list $jaas $web)) }}
    {{- else }}
      {{- $others = append $others . }}
    {{- end }}
  {{- end }}
  {{- $_ = set $pod "volumes" (prepend $others $context) }}
{{- end }}
---
{{ include "zookage.resource" (list $ $resource $labels) }}
---
{{ include "zookage.baseResource" (list $ "base/tez/ui/service.yaml" $labels) }}
{{- end }}
