{{/*
Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
*/}}

{{- define "zookage.configFile" -}}
{{- if eq (index .root.Files .path) nil -}}
{{- fail (printf "chart file %s not found" .path) -}}
{{- end -}}
{{- .root.Files.Get .path -}}
{{- end -}}

{{- if index (.Values.components | default dict) "common" }}
{{- $inventory := required "files/helm-config.yaml is missing" (.Files.Get "files/helm-config.yaml") | fromYaml }}
{{- with $inventory.Error }}
  {{- fail (printf "invalid files/helm-config.yaml: %s" .) }}
{{- end }}
{{- $settings := dict "common" (dict) "hdfs" (dict) "mapreduce" (dict) }}
{{- range $feature, $defaults := $inventory.features }}
  {{- if include "zookage.feature" (list $ $feature) }}
    {{- $_ := mergeOverwrite $settings $defaults }}
  {{- end }}
{{- end }}
{{- $_ := mergeOverwrite $settings (.Values.config | default dict) }}

{{- range $name, $group := $inventory.configMaps }}
{{- $values := $settings.common }}
{{- if $group.scope }}
  {{- $values = mergeOverwrite (deepCopy $values) (index $settings $group.scope) }}
{{- end }}
{{- $context := dict "Values" $values "Template" $.Template }}
{{- $data := dict }}
{{- range $file := $group.files }}
  {{- $text := include "zookage.configFile" (dict "root" $ "path" (printf "base/common/config/%s" $file)) }}
  {{- if contains "{{" $text }}
    {{- $text = tpl $text $context }}
    {{- if hasSuffix ".json" $file }}
      {{- $_ := mustFromJson $text }}
    {{- end }}
  {{- end }}
  {{- $_ := set $data (base $file) $text }}
{{- end }}
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: {{ $name }}
  namespace: zookage
  labels:
    component: config
    owner: zookage
  {{- with $group.scope }}
  annotations:
    zookage.io/config-values: {{ . }}-config-values
  {{- end }}
data:
  {{- toYaml $data | nindent 2 }}
{{- with $group.binaryFiles }}
binaryData:
  {{- range $file := . }}
  {{ base $file }}: {{ include "zookage.configFile" (dict "root" $ "path" (printf "base/common/config/%s" $file)) | b64enc | quote }}
  {{- end }}
{{- end }}
{{- end }}
{{- range $name, $environment := $inventory.environments }}
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: {{ $name }}
  namespace: zookage
  labels:
    component: env
    owner: zookage
data:
  {{- toYaml $environment | nindent 2 }}
{{- end }}
{{- end }}
