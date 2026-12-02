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

{{/* An explicit per-service switch takes precedence over the cluster-wide setting. */}}
{{- define "zookage.feature" -}}
{{- $values := (index . 0).Values -}}
{{- $name := index . 1 -}}
{{- $kerberos := eq $values.security.authentication "kerberos" -}}
{{- $llap := eq $values.hive.executionMode "llap" -}}
{{- $enabled := false -}}
{{- if hasKey $values.features $name -}}
  {{- $enabled = index $values.features $name -}}
{{- else if hasPrefix "client-" $name -}}
  {{- $enabled = index $values.clients (trimPrefix "client-" $name) -}}
{{- else if eq $name "authn-yarn-llap" -}}
  {{- $enabled = and $kerberos $llap -}}
{{- else if hasPrefix "authn-" $name -}}
  {{- $enabled = $kerberos -}}
{{- else if hasPrefix "authz-" $name -}}
  {{- $enabled = eq $values.security.authorization "ranger" -}}
{{- else if eq $name "llap-hive" -}}
  {{- $enabled = $llap -}}
{{- else if eq $name "ha-hdfs" -}}
  {{- $enabled = $values.hdfs.ha.enabled -}}
{{- else if eq $name "ha-yarn" -}}
  {{- $enabled = $values.yarn.ha.enabled -}}
{{- else -}}
  {{- fail (printf "unknown ZooKage feature %q" $name) -}}
{{- end -}}
{{- if $enabled -}}true{{- end -}}
{{- end -}}
