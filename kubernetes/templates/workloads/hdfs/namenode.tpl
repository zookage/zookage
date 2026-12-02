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

{{- define "zookage.hdfs.highAvailability" -}}
initContainers:
- name: wait-for-zookeeper
  image: zookage-util
  args: [wait-for-rollout, statefulset/zookeeper-server]
- name: format-zookeeper
  image: zookage-hadoop
  command: [/bin/bash]
  args:
  - -c
  - |
    index=${POD_NAME##*-}
    if [[ "$index" -eq 0 ]]; then
      "${HADOOP_HOME}/bin/hdfs" zkfc -formatZK
    fi
  envFrom: &hadoopEnv
  - configMapRef:
      name: hadoop-env
  env:
  - name: POD_NAME
    valueFrom:
      fieldRef:
        fieldPath: metadata.name
  securityContext: &hdfsUser
    runAsUser: 1011
    runAsGroup: 1010
  volumeMounts: &failoverMounts
  - name: hadoop-conf
    mountPath: /etc/hadoop/conf
  - name: kerberos-conf
    mountPath: /etc/krb5.conf
    subPath: krb5.conf
  - name: hadoop-secret
    mountPath: /run/secrets/zookage/hadoop
  - name: hdfs-secret
    mountPath: /run/secrets/zookage/hdfs
  - name: mnt
    mountPath: /mnt
- name: wait-for-journalnode
  image: zookage-util
  args: [wait-for-rollout, statefulset/hdfs-journalnode]
containers:
- name: zkfc
  image: zookage-hadoop
  command: [$(HADOOP_HOME)/bin/hdfs]
  args: [zkfc]
  envFrom: *hadoopEnv
  securityContext: *hdfsUser
  volumeMounts: *failoverMounts
{{- end }}

{{- if index .Values.components "hdfs" }}
{{- $labels := dict "component" "hdfs" "service" "namenode" "tier" "backend" }}
{{- $resource := .Files.Get "base/hdfs/namenode/service.yaml" | fromYaml }}
{{- if include "zookage.feature" (list $ "authn-hdfs") }}
  {{- $_ := set $resource.spec "ports" (list (dict "name" "https" "port" 9871)) }}
{{- end }}
---
{{ include "zookage.resource" (list $ $resource $labels) }}
{{- $resource = .Files.Get "base/hdfs/namenode/statefulset.yaml" | fromYaml }}
{{- $pod := $resource.spec.template.spec }}
{{- $waitForDependencies := first $pod.initContainers }}
{{- $afterDependencies := rest $pod.initContainers }}
{{- if include "zookage.feature" (list $ "authn-hdfs") }}
  {{- $command := "docker-entrypoint.sh wait-for-rollout deployment/kerberos-kdc\ndocker-entrypoint.sh wait-for-dns\n" }}
  {{- $_ := set $waitForDependencies "args" (list "/bin/bash" "-ec" $command) }}
{{- end }}
{{- if include "zookage.feature" (list $ "authz-hdfs") }}
  {{- $server := first $pod.containers }}
  {{- $containers := list $server }}
  {{- range $pod.initContainers }}
    {{- if eq .name "format" }}
      {{- $containers = append $containers . }}
    {{- end }}
  {{- end }}
  {{- include "zookage.mountRangerPlugin" (list $pod $containers) }}
  {{- $classpath := dict "name" "HADOOP_CLASSPATH" "value" "/opt/ranger/ranger-hdfs-plugin/lib/*" }}
  {{- range $containers }}
    {{- $_ := set . "env" (prepend .env $classpath) }}
  {{- end }}
  {{- include "zookage.prependWait" (list $pod "wait-for-ranger-setup" "wait-for-job" "ranger-policies") }}
{{- end }}
{{- if include "zookage.feature" (list $ "ha-hdfs") }}
  {{- $ha := include "zookage.hdfs.highAvailability" . | fromYaml }}
  {{- $_ := set $resource.spec "replicas" 2 }}
  {{- $_ = set $pod "containers" (concat $ha.containers $pod.containers) }}
{{/* With HA, wait for the Ranger policy job after the JournalNode is ready. */}}
  {{- if include "zookage.feature" (list $ "authz-hdfs") }}
    {{- $afterDependencies = prepend $afterDependencies (first $pod.initContainers) }}
  {{- end }}
  {{- $_ = set $pod "initContainers" (concat (list $waitForDependencies) $ha.initContainers $afterDependencies) }}
{{- end }}
---
{{ include "zookage.resource" (list $ $resource $labels) }}
{{- end }}
