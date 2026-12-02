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

{{- define "zookage.zookeeper.kerberosEnv" -}}
- name: POD_NAME
  valueFrom:
    fieldRef:
      fieldPath: metadata.name
- name: JMXDISABLE
  value: "true"
- name: SERVER_JVMFLAGS
  value: >-
    --add-opens=java.base/java.lang=ALL-UNNAMED
    -Djava.security.auth.login.config=/etc/zookeeper/conf/server-jaas.conf
    -Dzookage.zookeeper.server.principal=zookeeper/$(POD_NAME).zookeeper-server.zookage.svc.cluster.local@ZOOKAGE.LOCAL
{{- end }}

{{- if index .Values.components "zookeeper" }}
{{- $labels := dict "component" "zookeeper" "service" "server" "tier" "backend" }}
---
{{ include "zookage.baseResource" (list $ "base/zookeeper/server/service.yaml" $labels) }}
{{- $resource := .Files.Get "base/zookeeper/server/statefulset.yaml" | fromYaml }}
{{- $pod := $resource.spec.template.spec }}
{{- if include "zookage.feature" (list $ "authn-zookeeper") }}
  {{- include "zookage.prependWait" (list $pod "wait-for-kdc" "wait-for-rollout" "deployment/kerberos-kdc") }}
  {{- $_ := set (first $pod.containers) "env" (include "zookage.zookeeper.kerberosEnv" . | fromYamlArray) }}
{{- end }}
---
{{ include "zookage.resource" (list $ $resource $labels) }}
{{- end }}
