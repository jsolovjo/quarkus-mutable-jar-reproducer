#!/usr/bin/env bash

echo "Starting Quarkus with reaugmentation to enable OIDC..."

# Trigger reaugmentation with OIDC enabled
# This will fail with AccessDeniedException: /zip-builder-files<random>
java -Dquarkus.http.host=0.0.0.0 -Dquarkus.oidc.enabled=true -Dquarkus.launch.rebuild=true -Djava.io.tmpdir=/deployments/tmp -jar /deployments/quarkus-run.jar
