# ZooKage

ZooKage helps you run big data animals in a sandbox environment.

## Supported components

You can launch the following components on Kubernetes on Docker Desktop with a single command.

* Apache Hadoop(HDFS, YARN, MapReduce)
* Apache HBase
* Apache Hive
* Apache Ozone
* Apache Spark
* Apache Tez
* Apache ZooKeeper
* Trino

## How to use

See the [document](https://zookage.org/) and [Quick Start](https://zookage.org/docs/quick-start).

### Try the Helm prototype

`./bin/up` uses Kustomize by default. With Helm installed, run `./bin/up --helm` for the default cluster or choose one of `all`, `auth`, `ha`, `llap`, and `llap-auth`. For example, `./bin/up --helm llap-auth` starts the LLAP cluster with Kerberos. To inspect the same manifests locally, run

```sh
helm template zookage ./kubernetes --namespace zookage -f kubernetes/profiles/llap-auth.yaml
```

The chart lets you select Kerberos authentication (`security.authentication=kerberos`), Ranger authorization (`security.authorization=ranger`), and Hive LLAP (`hive.executionMode=llap`) independently. Set shared template values in `config.common`. Use `config.hdfs` and `config.mapreduce` to override shared settings in the HDFS and MapReduce versions of `core-site.xml`. See the [chart defaults](kubernetes/values.yaml) and [profile overrides](kubernetes/profiles).

Start with a fresh `zookage` namespace when first trying the chart or switching renderers. The chart uses fixed names for ConfigMaps and Secrets, and existing Jobs have immutable Pod templates that can still reference the previous renderer's names. On subsequent Helm runs, changing only a ConfigMap or Secret leaves existing Pods running. Restart affected workloads that read those settings at startup.
