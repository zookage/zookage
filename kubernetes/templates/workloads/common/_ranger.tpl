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

{{/* Mount the Ranger plugin distribution read-only from its image volume. */}}
{{- define "zookage.mountRangerPlugin" -}}
{{- $pod := index . 0 -}}
{{- $mount := dict "name" "ranger-src" "mountPath" "/opt/ranger" "subPath" "opt/ranger" -}}
{{- range index . 1 -}}
  {{- $_ := set . "volumeMounts" (prepend .volumeMounts $mount) -}}
{{- end -}}
{{- $volume := dict "name" "ranger-src" "image" (dict "reference" "zookage-ranger" "pullPolicy" "IfNotPresent") -}}
{{- $_ := set $pod "volumes" (prepend $pod.volumes $volume) -}}
{{- end -}}
