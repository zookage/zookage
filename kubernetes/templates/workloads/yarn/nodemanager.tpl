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

{{- define "zookage.yarn.secureNodeManager" -}}
initContainers:
- name: wait-for-kdc
  image: zookage-util
  args:
  - wait-for-rollout
  - deployment/kerberos-kdc
- name: initialize-sssd
  image: zookage-hadoop
  command:
  - /bin/bash
  - -euc
  args:
  - |
    install -d -o 0 -g 0 -m 0755 /var/lib/sss/pipes
    install -d -o 0 -g 0 -m 0700 /var/lib/sss/pipes/private
  securityContext:
    runAsUser: 0
    runAsGroup: 0
  volumeMounts:
  - name: sssd-pipes
    mountPath: /var/lib/sss/pipes
containers:
- name: nodemanager
  command:
  - /bin/bash
  - -c
  args:
  - |
    until getent passwd zookage > /dev/null; do
      sleep 1
    done
    exec "${HADOOP_HOME}/bin/yarn" nodemanager
  env:
  - name: JAVA_TOOL_OPTIONS
    value: --add-opens=java.base/java.lang=ALL-UNNAMED
  - name: YARN_NODEMANAGER_OPTS
    # yamllint disable-line rule:line-length
    value: -agentlib:jdwp=transport=dt_socket,server=y,suspend=n,address=*:5005
  securityContext:
    allowPrivilegeEscalation: true
  volumeMounts:
  - name: sssd-pipes
    mountPath: /var/lib/sss/pipes
    readOnly: true
- name: sssd
  image: zookage-hadoop
  command:
  - /usr/sbin/sssd
  args:
  - --interactive
  - --logger=stderr
  readinessProbe:
    exec:
      command:
      - getent
      - passwd
      - zookage
  securityContext:
    runAsUser: 0
    runAsGroup: 0
  volumeMounts:
  - name: sssd-conf
    mountPath: /etc/sssd/sssd.conf
    subPath: sssd.conf
  - name: sssd-run
    mountPath: /run/sssd
  - name: sssd-pipes
    mountPath: /var/lib/sss/pipes
volumes:
- name: sssd-conf
  configMap:
    name: sssd-conf
    defaultMode: 0600
- name: sssd-run
  emptyDir: {}
- name: sssd-pipes
  emptyDir: {}
{{- end }}

{{- if index .Values.components "yarn" }}
{{- $labels := dict "component" "yarn" "service" "nodemanager" "tier" "backend" }}
---
{{ include "zookage.baseResource" (list $ "base/yarn/nodemanager/service.yaml" $labels) }}
{{- $resource := .Files.Get "base/yarn/nodemanager/statefulset.yaml" | fromYaml }}
{{- $pod := $resource.spec.template.spec }}
{{- if include "zookage.feature" (list $ "authn-yarn") }}
  {{- $auth := include "zookage.yarn.secureNodeManager" . | fromYaml }}
  {{- $_ := set $pod "initContainers" (concat $auth.initContainers $pod.initContainers) }}
  {{- $nm := first $pod.containers }}
  {{- $secure := first $auth.containers }}
  {{- $_ = set $nm "command" $secure.command }}
  {{- $_ = set $nm "args" $secure.args }}
  {{- $_ = set $nm "env" (concat $secure.env $nm.env) }}
  {{- $_ = set $nm "securityContext" (mergeOverwrite $nm.securityContext $secure.securityContext) }}
  {{- $_ = set $nm "volumeMounts" (concat $secure.volumeMounts $nm.volumeMounts) }}
  {{- $_ = set $pod "containers" (concat $pod.containers (rest $auth.containers)) }}
  {{- $_ = set $pod "volumes" (concat $auth.volumes $pod.volumes) }}
{{- end }}
{{- if include "zookage.feature" (list $ "authn-yarn-llap") }}
  {{- $nm := first $pod.containers }}
  {{- $mount := dict "name" "hive-secret" "mountPath" "/run/secrets/zookage/hive" }}
  {{- $_ := set $nm "volumeMounts" (prepend $nm.volumeMounts $mount) }}
  {{- $volume := dict "name" "hive-secret" "secret" (dict "secretName" "hive-secret" "defaultMode" 0444) }}
  {{- $_ = set $pod "volumes" (prepend $pod.volumes $volume) }}
{{- end }}
---
{{ include "zookage.resource" (list $ $resource $labels) }}
{{- end }}
