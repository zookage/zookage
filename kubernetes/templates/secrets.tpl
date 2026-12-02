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

{{- if index (.Values.components | default dict) "common" }}
{{- $inventory := .Files.Get "files/helm-config.yaml" | fromYaml }}
{{- range $name, $group := $inventory.secrets }}
---
apiVersion: v1
kind: Secret
metadata:
  name: {{ $name }}
  namespace: zookage
  labels:
    component: secret
    owner: zookage
type: Opaque
data:
  {{- range $key, $value := $group.data }}
  {{ $key }}: {{ $value | b64enc | quote }}
  {{- end }}
  {{- range $file := $group.files }}
  {{ base $file }}: {{ include "zookage.configFile" (dict "root" $ "path" (printf "base/common/secret/%s" $file)) | b64enc | quote }}
  {{- end }}
{{- end }}
{{- end }}
