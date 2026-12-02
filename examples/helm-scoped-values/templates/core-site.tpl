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

{{- $source := required "Pass core-site.xml with --set-file coreSiteTemplate=<path>" .Values.coreSiteTemplate }}
{{- $scopes := dict
  "hadoop-conf" (dict)
  "hadoop-hdfs-conf" .Values.hdfs
  "hadoop-mapreduce-conf" .Values.mapreduce
}}
{{- range $name, $overrides := $scopes }}
{{- $values := mustMergeOverwrite (deepCopy $.Values.common) $overrides }}
---
apiVersion: v1
kind: ConfigMap
metadata:
  name: {{ $name }}
data:
  core-site.xml: |
{{- tpl $source (dict "Values" $values "Template" $.Template) | nindent 4 }}
{{- end }}
