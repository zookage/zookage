# Shared and service-specific Hadoop settings with Helm

This example renders the `core-site.xml` entry of three ConfigMaps from ZooKage's existing Hadoop template. The [values file](values.yaml) uses the Kerberos settings from the HDFS and MapReduce authentication patches.

Run this from the repository root:

```sh
helm template scoped-values ./examples/helm-scoped-values \
  --set-file coreSiteTemplate=kubernetes/base/common/config/hadoop/core-site.xml
```

| Output ConfigMap | Values used | HTTP authentication in `core-site.xml` |
| --- | --- | --- |
| `hadoop-conf` | `common` | The empty type omits the HTTP authentication properties. |
| `hadoop-hdfs-conf` | `common` plus `hdfs` | Uses the HDFS keytab and the `HTTP/_HOST` principal. |
| `hadoop-mapreduce-conf` | `common` plus `mapreduce` | Uses the MapReduce keytab, the History Server principal and the authentication filter initializer. |

All three inherit Kerberos authentication and RPC privacy. The [Helm template](templates/core-site.tpl) copies `common` for each output, merges the service's values over that copy, and passes the result as `.Values` to the XML template. Edit a shared setting once under `common`, or set the same key under one service to change just that service.
