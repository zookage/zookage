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

{{- /* ConfigMaps built from files. Values are globs relative to base/common/config. */ -}}
{{- define "zookage.configFiles" -}}
hadoop-conf: hadoop/{core-site.xml,hadoop-metrics2.properties,log4j.properties}
hadoop-hdfs-conf: hadoop/{core-site.xml,hadoop-metrics2.properties,log4j.properties}
hadoop-mapreduce-conf: hadoop/{core-site.xml,hadoop-metrics2.properties,log4j.properties}
hadoop-yarn-conf: hadoop/*
shared-conf: shared/*
yarn-container-executor-conf: yarn/container-executor.cfg
hdfs-conf: hdfs/*
mapreduce-conf: mapreduce/*
yarn-conf: yarn/{capacity-scheduler.xml,ranger-yarn-audit.xml,ranger-yarn-policymgr-ssl.xml,ranger-yarn-security.xml,yarn-site.xml}
hbase-conf: hbase/*
hive-conf: hive/*
hive-metastore-conf: hive-metastore/*
keycloak-conf: keycloak/*
kerberos-conf: kerberos/*
openldap-conf: openldap/*
sssd-conf: sssd/*
ozone-conf: ozone/*
ranger-conf: ranger/*
spark-conf: spark/*
tez-conf: tez/*
tez-ui-conf: tez/ui/*
trino-catalog: trino/catalog/*
trino-conf: trino/*
zookeeper-conf: zookeeper/*
{{- end }}

{{- /* ConfigMaps built from environment variables. */ -}}
{{- define "zookage.configEnv" -}}
hadoop-env:
  HADOOP_HOME: /opt/hadoop
  HADOOP_CONF_DIR: /etc/hadoop/conf
  HADOOP_LOG_DIR: /mnt/log
  HADOOP_OPTIONAL_TOOLS: hadoop-aws
hbase-env:
  HBASE_HOME: /opt/hbase
  HBASE_CONF_DIR: /etc/hbase/conf
  HBASE_SECURITY_LOGGER: INFO,console
  HBASE_ZNODE_FILE: /mnt/hbase.znode
  LD_LIBRARY_PATH: /opt/hadoop/lib/native
httpfs-env:
  HTTPFS_TEMP: /mnt/tmp
  HADOOP_LOG_DIR: /mnt/log
  # for Hadoop 2.x
  HTTPFS_LOG: /mnt/log
  HTTPFS_SILENT: "false"
  HTTPFS_CONFIG: /etc/hadoop/conf
  CATALINA_BASE: /mnt/catalina
hive-env:
  HIVE_HOME: /opt/hive
  HIVE_CONF_DIR: /etc/hive/conf
hive-metastore-env:
  METASTORE_HOME: /opt/hive-metastore
  METASTORE_CONF_DIR: /etc/hive-metastore/conf
java-env:
  JAVA_TOOL_OPTIONS: "-agentlib:jdwp=transport=dt_socket,server=y,suspend=n,address=*:5005 --add-opens=java.base/java.lang=ALL-UNNAMED"
ozone-env:
  OZONE_HOME: /opt/ozone
  OZONE_CONF_DIR: /etc/ozone/conf
  OZONE_LOG_DIR: /mnt/log
  OZONE_OPTS: -Dnative.lib.tmp.dir=/tmp
ranger-env:
  RANGER_HOME: /opt/ranger
  RANGER_CONF: /etc/ranger/conf
spark-env:
  SPARK_HOME: /opt/spark
  SPARK_CONF_DIR: /etc/spark/conf
  LD_LIBRARY_PATH: /opt/hadoop/lib/native
tez-env:
  TEZ_JARS: /opt/tez
  TEZ_CONF_DIR: /etc/tez/conf
trino-env:
  TRINO_HOME: /opt/trino
  TRINO_CONFIG: /etc/trino/conf/cli.properties
zookeeper-env:
  ZOOCFGDIR: /etc/zookeeper/conf
  ZOO_LOG_DIR: /mnt/log
{{- end }}

{{- /* Secrets built from files. Values are globs relative to base/common/secret. */ -}}
{{- define "zookage.secretFiles" -}}
client-secret: client/*
trino-secret: trino-coordinator/*
trino-kerberos-secret: trino/*
hadoop-secret: hadoop/*.jceks
hbase-secret: hbase/*
hdfs-secret: hdfs/*
hive-secret: hive/*
hive-metastore-secret: hive-metastore/*.jceks
mapreduce-secret: mapreduce/*
ozone-secret: ozone/*
ranger-secret: ranger/*
spark-secret: spark/*
tez-secret: tez/*
yarn-secret: yarn/*
zookeeper-secret: zookeeper/*
{{- end }}

{{- /* Secrets built from environment variables. */ -}}
{{- define "zookage.secretEnv" -}}
aws-secret-env:
  AWS_ACCESS_KEY_ID: zookage
  AWS_SECRET_ACCESS_KEY: zookage-dummy
trino-secret-env:
  TRINO_REST_CATALOG_OAUTH2_CLIENT_ID: trino
  TRINO_REST_CATALOG_OAUTH2_CLIENT_SECRET: trino
  TRINO_INTERNAL_SHARED_SECRET: trino
spark-secret-env:
  SPARK_JWS_SECRET_KEY: sb3XQK_dKB-L2Q-Ms0RDSCWpoM-Jdgbx9cUA46K-2js
{{- end }}

{{- /* Content of a file with its templates evaluated: (list $ path values). */ -}}
{{- define "zookage.renderFile" -}}
{{- $root := index . 0 -}}
{{- $content := $root.Files.Get (index . 1) -}}
{{- if contains "{{" $content -}}
{{- tpl $content (dict "Values" (index . 2) "Template" $root.Template) -}}
{{- else -}}
{{- $content -}}
{{- end -}}
{{- end }}

{{- /* Data of the named ConfigMap or Secret, as it appears in the manifest: (list $ name). */ -}}
{{- define "zookage.data" -}}
{{- $root := index . 0 -}}
{{- $name := index . 1 -}}
{{- $configFiles := include "zookage.configFiles" $root | fromYaml -}}
{{- $configEnv := include "zookage.configEnv" $root | fromYaml -}}
{{- $secretFiles := include "zookage.secretFiles" $root | fromYaml -}}
{{- $secretEnv := include "zookage.secretEnv" $root | fromYaml -}}
{{- if hasKey $configFiles $name -}}
{{- $values := include "zookage.configValues" (list $root $name) | fromYaml -}}
{{- $data := dict -}}
{{- $binaryData := dict -}}
{{- range $path, $_ := $root.Files.Glob (printf "base/common/config/%s" (index $configFiles $name)) -}}
{{- if has (base $path) (list ".k5.ZOOKAGE.LOCAL" "zookage-truststore.jks") -}}
{{- $_ := set $binaryData (base $path) ($root.Files.Get $path | b64enc) -}}
{{- else -}}
{{- $_ := set $data (base $path) (include "zookage.renderFile" (list $root $path $values)) -}}
{{- end -}}
{{- end -}}
{{- if not (or $data $binaryData) }}{{ fail (printf "no files found for ConfigMap %s" $name) }}{{ end -}}
{{- with $binaryData -}}
binaryData: {{ toYaml . | nindent 2 }}
{{ end -}}
{{- with $data -}}
data: {{ toYaml . | nindent 2 }}
{{- end -}}
{{- else if hasKey $configEnv $name -}}
data: {{ index $configEnv $name | toYaml | nindent 2 }}
{{- else if hasKey $secretFiles $name -}}
{{- $data := dict -}}
{{- range $path, $_ := $root.Files.Glob (printf "base/common/secret/%s" (index $secretFiles $name)) -}}
{{- $_ := set $data (base $path) ($root.Files.Get $path | b64enc) -}}
{{- end -}}
{{- if not $data }}{{ fail (printf "no files found for Secret %s" $name) }}{{ end -}}
data: {{ toYaml $data | nindent 2 }}
{{- else if hasKey $secretEnv $name -}}
stringData: {{ index $secretEnv $name | toYaml | nindent 2 }}
{{- else -}}
{{- fail (printf "unknown ConfigMap or Secret %s" $name) -}}
{{- end -}}
{{- end }}

{{- /*
Hash of the ConfigMaps and Secrets a Pod uses: (list $ name...). As a Pod annotation, it restarts only the
Pods whose configuration changed.
*/ -}}
{{- define "zookage.checksum" -}}
{{- $root := first . -}}
{{- $data := list -}}
{{- range rest . -}}
{{- $data = append $data (include "zookage.data" (list $root .)) -}}
{{- end -}}
{{- $data | join "\n" | sha256sum -}}
{{- end }}
