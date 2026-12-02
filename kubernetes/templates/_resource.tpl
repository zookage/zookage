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

{{/* Apply the selectors, namespace and image overrides shared by ZooKage's workloads. */}}
{{- define "zookage.resource" -}}
{{- $root := index . 0 -}}
{{- $resource := index . 1 -}}
{{- $labels := merge (dict "owner" "zookage") (index . 2) -}}
{{- $_ := set $resource.metadata "labels" (merge (deepCopy $labels) ($resource.metadata.labels | default dict)) -}}
{{- if ne $resource.kind "Namespace" -}}
  {{- $_ := set $resource.metadata "namespace" "zookage" -}}
{{- end -}}
{{- if eq $resource.kind "RoleBinding" -}}
  {{- range $resource.subjects -}}
    {{- if eq .kind "ServiceAccount" -}}
      {{- $_ := set . "namespace" "zookage" -}}
    {{- end -}}
  {{- end -}}
{{- end -}}
{{- if eq $resource.kind "Service" -}}
  {{- $_ := set $resource.spec "selector" (merge (deepCopy $labels) ($resource.spec.selector | default dict)) -}}
{{- end -}}
{{- if has $resource.kind (list "Deployment" "StatefulSet" "Job") -}}
  {{- $template := $resource.spec.template -}}
  {{- $metadata := default dict $template.metadata -}}
  {{- $_ := set $metadata "labels" (merge (deepCopy $labels) ($metadata.labels | default dict)) -}}
  {{- $_ := set $template "metadata" $metadata -}}
  {{- if ne $resource.kind "Job" -}}
    {{- $selector := $resource.spec.selector -}}
    {{- $_ := set $selector "matchLabels" (merge (deepCopy $labels) ($selector.matchLabels | default dict)) -}}
  {{- end -}}
  {{- range concat ($template.spec.initContainers | default list) $template.spec.containers -}}
    {{- $_ := set . "image" (index $root.Values.images .image | default .image) -}}
  {{- end -}}
  {{- range $template.spec.volumes -}}
    {{- with .image -}}
      {{- $_ := set . "reference" (index $root.Values.images .reference | default .reference) -}}
    {{- end -}}
  {{- end -}}
{{- end -}}
{{ toYaml $resource }}
{{- end -}}

{{- define "zookage.baseResource" -}}
{{- $root := index . 0 -}}
{{- $path := index . 1 -}}
{{- $resource := required (printf "missing workload manifest %s" $path) ($root.Files.Get $path) | fromYaml -}}
{{- include "zookage.resource" (list $root $resource (index . 2)) -}}
{{- end -}}
