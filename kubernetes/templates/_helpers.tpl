{{- /*
Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.
*/ -}}


{{- /* Labels shared by metadata and selectors: (list component service tier). Empty values are omitted. */ -}}
{{- define "zookage.labels" -}}
owner: zookage
component: {{ index . 0 }}
{{- with index . 1 }}
service: {{ . }}
{{- end }}
{{- with index . 2 }}
tier: {{ . }}
{{- end }}
{{- end }}

{{- /* Image reference: (list $ key-of-values.images). */ -}}
{{- define "zookage.image" -}}
{{- $image := index (index . 0).Values.images (index . 1) -}}
{{ $image.repository }}:{{ $image.tag }}
{{- end }}

{{- /* Init containers shared by several services. The argument is $. */ -}}
{{- define "zookage.waitForDns" -}}
- name: wait-for-dns
  image: {{ include "zookage.image" (list $ "util") }}
  args:
  - wait-for-dns
{{- end }}

{{- define "zookage.waitForKdc" -}}
- name: wait-for-kdc
  image: {{ include "zookage.image" (list $ "util") }}
  args:
  - wait-for-rollout
  - deployment/kerberos-kdc
{{- end }}

{{- define "zookage.waitForKeycloak" -}}
- name: wait-for-keycloak
  image: {{ include "zookage.image" (list $ "util") }}
  args:
  - wait-for-rollout
  - deployment/keycloak-server
{{- end }}

{{- define "zookage.waitForRanger" -}}
- name: wait-for-ranger-setup
  image: {{ include "zookage.image" (list $ "util") }}
  args:
  - wait-for-job
  - ranger-policies
{{- end }}

{{- define "zookage.waitForZookeeper" -}}
- name: wait-for-zookeeper
  image: {{ include "zookage.image" (list $ "util") }}
  args:
  - wait-for-rollout
  - statefulset/zookeeper-server
{{- end }}
