# Mutable-Jar Reaugmentation Reproducer

This project demonstrates the AccessDeniedException issue when performing mutable-jar
reaugmentation in a container running as a non-root user.

## Issue

When running Quarkus 3.30.1 with `-Dquarkus.launch.rebuild=true` as a non-root user
(user 185), the ParallelCommonsCompressArchiveCreator tries to create temporary
directories at root level (`/zip-builder-files<random>`), which fails with
AccessDeniedException.

It worked correctly in Quarkus 3.27.0.

## How to Reproduce

### With Quarkus 3.30.1

1. Build the application:
   ```bash
   mvn clean package -DskipTests
   ```

2. Build the image:
   ```bash
   podman build -f src/main/docker/Dockerfile.jvm -t mutable-jar-reproducer:3.30.1 .
   ```

3. Run the container:
   ```bash
   podman run --rm mutable-jar-reproducer:3.30.1
   ```

**Result:** Fails with `java.nio.file.AccessDeniedException: /zip-builder-files<random>`

### With Quarkus 3.27.0

1. Change Quarkus version in `pom.xml`:
   ```xml
   <quarkus.platform.version>3.27.0</quarkus.platform.version>
   ```

2. Build the application:
   ```bash
   mvn clean package -DskipTests
   ```

3. Build the image:
   ```bash
   podman build -f src/main/docker/Dockerfile.jvm -t mutable-jar-reproducer:3.27.0 .
   ```

4. Run the container:
   ```bash
   podman run --rm mutable-jar-reproducer:3.27.0
   ```

**Result:** The application starts and completes augmentation:
```
Starting Quarkus with reaugmentation to enable OIDC...
INFO  [io.qua.dep.QuarkusAugmentor] (main) Quarkus augmentation completed in 1421ms
```

## A potential regression

The same code works in 3.27.0 but fails in 3.30.1

| Version | Result  | Output                                              |
|---------|---------|-----------------------------------------------------|
| 3.27.0  | Success | `Quarkus augmentation completed in 1421ms`          |
| 3.30.1  | Failure | `AccessDeniedException: /zip-builder-files<random>` |

## Technical Details

### Expected Behavior

Application should start successfully with OIDC enabled via reaugmentation.

### Actual Behavior

```
java.nio.file.AccessDeniedException: /zip-builder-files<random-number>
	at java.base/sun.nio.fs.UnixFileSystemProvider.createDirectory(UnixFileSystemProvider.java:397)
	at java.base/java.nio.file.Files.createDirectory(Files.java:700)
	at java.base/java.nio.file.TempFileHelper.createTempDirectory(TempFileHelper.java:171)
	at java.base/java.nio.file.Files.createTempDirectory(Files.java:976)
	at io.quarkus.deployment.pkg.jar.ParallelCommonsCompressArchiveCreator.<init>(ParallelCommonsCompressArchiveCreator.java:76)
	at io.quarkus.deployment.pkg.jar.FastJarBuilder.build(FastJarBuilder.java:166)
	at io.quarkus.deployment.pkg.steps.JarResultBuildStep.buildRunnerJar(JarResultBuildStep.java:155)
```

### A potential root cause

The `ParallelCommonsCompressArchiveCreator` (introduced in 3.29.x for performance)
calls `Files.createTempDirectory(Paths.get("/"), "zip-builder-files")`, which:
1. Tries to create `/zip-builder-files<random>` at the root filesystem level
2. Ignores the `-Djava.io.tmpdir` system property (expected Java behavior)
3. Fails because user 185 cannot write to `/` in containers

## Environment

- Quarkus: 3.30.1 (broken) / 3.27.0 (works)
- Java: 17
- Container runtime: Podman / Docker
- Container user: 185 (non-root)
- Package type: mutable-jar

## Notes

- Setting `-Djava.io.tmpdir` doesn't help because `Files.createTempDirectory` ignores this property
- `chmod g+w /` in Dockerfile doesn't persist in secure container runtimes (Podman/Kubernetes)
- We use a single Docker image that can be reaugmented at runtime
  to enable/disable OIDC authentication for different test scenarios
