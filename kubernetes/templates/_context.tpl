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

{{- /*
The settings that templates use, derived from .Values.services: {{ $z := include "zookage.context" $ | fromYaml }}

  enabled.<service>         the service runs, because it is enabled or because another running service needs it
  authentication.<service>  clients of the service must authenticate; authentication.hadoop also makes every
                            service use Kerberos to connect to Hadoop
  authorization.<service>   Ranger authorizes access to the service
  ha.<service>              the service runs in high availability mode
  llap                      Hive runs queries on LLAP daemons
*/ -}}
{{- define "zookage.context" -}}
{{- $services := .Values.services -}}
{{- range list "hdfs" "yarn" "mapreduce" -}}
{{- if hasKey (index $services .) "authentication" -}}
{{- fail (printf "services.%s.authentication is not supported: HDFS, YARN, and MapReduce share services.hadoop.authentication" .) -}}
{{- end -}}
{{- end -}}

{{- $enabled := dict -}}
{{- range $name, $service := $services -}}
{{- if $service.enabled }}{{ $_ := set $enabled $name true }}{{ end -}}
{{- end -}}

{{- $needs := dict
  "hbase" (list "hdfs" "zookeeper")
  "hdfs" (list "openldap")
  "hive" (list "hiveMetastore" "tez" "yarn")
  "hiveMetastore" (list "hdfs" "postgres")
  "kerberos" (list "openldap")
  "keycloak" (list "openldap")
  "mapreduce" (list "yarn")
  "ozone" (list "openldap")
  "ranger" (list "openldap" "postgres")
  "spark" (list "yarn")
  "tez" (list "yarn")
  "trino" (list "hiveMetastore")
  "yarn" (list "hdfs")
-}}
{{- $_ := set $needs "client" (ternary (list "kerberos") list $services.hadoop.authentication) -}}
{{- range $name, $service := $services -}}
{{- $extra := list -}}
{{- if $service.authentication }}{{ $extra = append $extra "kerberos" }}{{ end -}}
{{- if $service.authorization }}{{ $extra = append $extra "ranger" }}{{ end -}}
{{- if or $service.ha $service.llap }}{{ $extra = append $extra "zookeeper" }}{{ end -}}
{{- $_ := set $needs $name (concat (index $needs $name | default list) $extra) -}}
{{- end -}}
{{- if $services.hadoop.authentication -}}
{{- $_ := set $needs "hdfs" (append $needs.hdfs "kerberos") -}}
{{- $_ := set $needs "hiveMetastore" (append $needs.hiveMetastore "keycloak") -}}
{{- $_ := set $needs "ranger" (append $needs.ranger "kerberos") -}}
{{- end -}}
{{- /* Each pass follows the needs one level deeper; no chain is longer than the number of services. */ -}}
{{- range $services -}}
{{- range $name := keys $enabled -}}
{{- range index $needs $name }}{{ $_ := set $enabled . true }}{{ end -}}
{{- end -}}
{{- end -}}

{{- $authentication := dict "hadoop" $services.hadoop.authentication -}}
{{- $authorization := dict -}}
{{- $ha := dict -}}
{{- range $name, $service := $services -}}
{{- $on := hasKey $enabled $name -}}
{{- $_ := set $enabled $name $on -}}
{{- if ne $name "hadoop" }}{{ $_ := set $authentication $name (and $on ($service.authentication | default false)) }}{{ end -}}
{{- $_ := set $authorization $name (and $on ($service.authorization | default false)) -}}
{{- $_ := set $ha $name (and $on ($service.ha | default false)) -}}
{{- end -}}
{{- $llap := and $enabled.hive $services.hive.llap -}}

{{- /* Reject combinations in which services could not connect to each other. */ -}}
{{- if and $authentication.hive (not $authentication.hadoop) -}}
{{- fail "services.hive.authentication requires services.hadoop.authentication" -}}
{{- end -}}
{{- if and $authentication.hbase (not (and $authentication.hadoop $authentication.zookeeper)) -}}
{{- fail "services.hbase.authentication requires services.hadoop.authentication and services.zookeeper.authentication" -}}
{{- end -}}
{{- if and $enabled.ozone $authentication.hadoop (not $authentication.ozone) -}}
{{- fail "services.hadoop.authentication requires services.ozone.authentication when Ozone runs" -}}
{{- end -}}
{{- if and $llap $authentication.hadoop (not $authentication.zookeeper) -}}
{{- fail "services.hive.llap with services.hadoop.authentication requires services.zookeeper.authentication" -}}
{{- end -}}
{{- if $authentication.zookeeper -}}
{{- if and $enabled.hbase (not $authentication.hbase) -}}
{{- fail "services.zookeeper.authentication requires services.hbase.authentication when HBase runs" -}}
{{- end -}}
{{- if and $llap (not $authentication.hadoop) -}}
{{- fail "services.zookeeper.authentication with services.hive.llap requires services.hadoop.authentication" -}}
{{- end -}}
{{- if or $ha.hdfs $ha.yarn -}}
{{- fail "services.zookeeper.authentication is not supported with services.hdfs.ha or services.yarn.ha" -}}
{{- end -}}
{{- end -}}

{{- dict "enabled" $enabled "authentication" $authentication "authorization" $authorization "ha" $ha "llap" $llap | toYaml -}}
{{- end }}

{{- /*
Values for the templates in config: (list $ name-of-ConfigMap). A missing key means the default
written in the template.
*/ -}}
{{- define "zookage.configValues" -}}
{{- $z := include "zookage.context" (index . 0) | fromYaml -}}
{{- $name := index . 1 -}}
{{- if $z.authentication.hadoop }}
hadoop_security_authentication: kerberos
hadoop_dfs_block_access_token_enable: "true"
hadoop_dfs_data_transfer_protection: authentication
hadoop_dfs_http_policy: HTTPS_ONLY
hadoop_yarn_nodemanager_container_executor_class: org.apache.hadoop.yarn.server.nodemanager.LinuxContainerExecutor
hadoop_yarn_timeline_service_http_authentication_type: kerberos
hive_metastore_catalog_servlet_auth: oauth2
tez_ui_authentication: kerberos
trino_iceberg_oauth2_enabled: "true"
{{- if eq $name "hadoop-hdfs-conf" }}
hadoop_http_authentication_type: kerberos
hadoop_http_authentication_kerberos_principal: HTTP/_HOST@ZOOKAGE.LOCAL
hadoop_http_authentication_kerberos_keytab: /run/secrets/zookage/hdfs/hdfs.keytab
{{- else if eq $name "hadoop-mapreduce-conf" }}
hadoop_http_filter_initializers: org.apache.hadoop.security.AuthenticationFilterInitializer
hadoop_http_authentication_type: kerberos
hadoop_http_authentication_kerberos_principal: HTTP/mapreduce-historyserver-0.mapreduce-historyserver.zookage.svc.cluster.local@ZOOKAGE.LOCAL
hadoop_http_authentication_kerberos_keytab: /run/secrets/zookage/mapreduce/mapreduce.keytab
{{- end }}
{{- end }}
{{- if or $z.authentication.hadoop $z.authentication.ozone }}
hadoop_rpc_protection: privacy
{{- end }}
{{- if $z.authentication.hbase }}
hbase_security_authentication: kerberos
hbase_security_authentication_ui: kerberos
{{- end }}
{{- if $z.authentication.hive }}
hive_server2_authentication: KERBEROS
{{- end }}
{{- if $z.authentication.ozone }}
ozone_security_enabled: "true"
{{- end }}
{{- if $z.authentication.trino }}
trino_authentication: kerberos
{{- end }}
{{- if $z.authentication.zookeeper }}
zookeeper_security_authentication: kerberos
{{- end }}
{{- if $z.authorization.hbase }}
hbase_coprocessor_classes: org.apache.ranger.authorization.hbase.RangerAuthorizationCoprocessor
{{- end }}
{{- if $z.authorization.hdfs }}
hadoop_dfs_namenode_inode_attributes_provider_class: org.apache.ranger.authorization.hadoop.RangerHdfsAuthorizer
{{- end }}
{{- if $z.authorization.hive }}
hive_security_authorization_manager: org.apache.ranger.authorization.hive.authorizer.RangerHiveAuthorizerFactory
{{- end }}
{{- if $z.authorization.hiveMetastore }}
metastore_security_authorization_manager: org.apache.ranger.authorization.hive.authorizer.RangerHiveAuthorizerFactory
metastore_pre_event_listeners: org.apache.hadoop.hive.ql.security.authorization.plugin.metastore.HiveMetaStoreAuthorizer
{{- end }}
{{- if $z.authorization.ozone }}
ozone_acl_authorizer_class: org.apache.ranger.authorization.ozone.authorizer.RangerOzoneAuthorizer
{{- end }}
{{- if $z.authorization.trino }}
trino_access_control_name: ranger
{{- end }}
{{- if $z.authorization.yarn }}
hadoop_yarn_acl_enable: "true"
hadoop_yarn_authorization_provider: org.apache.ranger.authorization.yarn.authorizer.RangerYarnAuthorizer
{{- end }}
{{- if $z.ha.hdfs }}
hadoop_dfs_ha_namenodes: namenode-0,namenode-1
hadoop_dfs_ha_automatic_failover_enabled: "true"
hadoop_dfs_ha_fencing_methods: shell(true)
hadoop_dfs_namenode_shared_edits_dir: "qjournal://\
  hdfs-journalnode-0.hdfs-journalnode.zookage.svc.cluster.local:8485;\
  hdfs-journalnode-1.hdfs-journalnode.zookage.svc.cluster.local:8485;\
  hdfs-journalnode-2.hdfs-journalnode.zookage.svc.cluster.local:8485/zookage"
{{- end }}
{{- if $z.ha.yarn }}
hadoop_yarn_resourcemanager_ha_enabled: "true"
hadoop_yarn_resourcemanager_ha_rm_ids: resourcemanager-0,resourcemanager-1
{{- end }}
{{- if $z.llap }}
hive_execution_mode: llap
hive_llap_daemon_service_hosts: "@llap0"
hive_llap_execution_mode: only
tez_am_shuffle_auxiliary_service_id: mapreduce_shuffle
{{- end }}
{{- end }}
