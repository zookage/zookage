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

{{- if index .Values.components "client" }}
{{- $labels := dict "component" "client" "service" "node" "tier" "client" }}
---
{{ include "zookage.baseResource" (list $ "base/client/node/service.yaml" $labels) }}
{{- $resource := .Files.Get "base/client/node/statefulset.yaml" | fromYaml }}
{{- $pod := $resource.spec.template.spec }}
{{/* Spark and Hive clients share hive-conf. Include that volume and mount once. */}}
{{- $client := first $pod.containers }}
{{- $volumes := list }}
{{- $mounts := list }}
{{- $seenVolumes := dict }}
{{- range $name := list "zookeeper" "trino" "tez" "spark" "ozone" "hive" "hbase" }}
  {{- if include "zookage.feature" (list $ (printf "client-%s" $name)) }}
    {{- $clientSpec := ($.Files.Get (printf "patches/client/%s.yaml" $name) | fromYaml).spec.template.spec }}
    {{- $options := first $clientSpec.containers }}
    {{- range $options.volumeMounts }}
      {{- if not (hasKey $seenVolumes .name) }}
        {{- $mounts = append $mounts . }}
      {{- end }}
    {{- end }}
    {{- range $clientSpec.volumes }}
      {{- if not (hasKey $seenVolumes .name) }}
        {{- $volumes = append $volumes . }}
        {{- $_ := set $seenVolumes .name true }}
      {{- end }}
    {{- end }}
    {{- if $options.env }}
      {{- $_ := set $client "env" (concat $options.env $client.env) }}
    {{- end }}
  {{- end }}
{{- end }}
{{- $_ := set $client "volumeMounts" (concat $mounts $client.volumeMounts) }}
{{- $_ = set $pod "volumes" (concat $volumes $pod.volumes) }}
{{- if include "zookage.feature" (list $ "authn-ozone") }}
  {{- include "zookage.prependWait" (list $pod "wait-for-ozone-setup" "wait-for-job" "ozone-setup") }}
{{- end }}
---
{{ include "zookage.resource" (list $ $resource $labels) }}
{{- end }}
