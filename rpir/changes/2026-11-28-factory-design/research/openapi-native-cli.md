# Generating a native CLI from the control plane's OpenAPI spec

Research date: 2026-11-28. Spike: `<spikes>/openapi-native-cli` (macOS 26.6.1, arm64).

## Conclusion

- **Answer:** JVM startup matters. Even `--help` costs 105 to 170 ms, and a JVM GET took 480 to 640 ms in the spike. Native images and Go take 6 to 14 ms. No off-the-shelf Gradle plugin turns OpenAPI into a native CLI. openapi-generator makes only the Java client (its one CLI generator emits a Bash/curl script), so the native CLI has to be assembled: the openapi-generator Gradle plugin, hand-written picocli commands and GraalVM Native Build Tools. The spike built that assembly and it works, with one reflection fix (about 14 ms per GET, a 30 MiB binary, a 31 to 37 s native build). Restish is the simplest option. It is the only tool tested that generates the commands themselves, at runtime from the spec, with no code or build (about 29 ms per GET). Start with Restish behind a `factory` wrapper script. Move to the Gradle/picocli/native build only if agents need a hand-shaped command surface or a binary that is versioned with the service.
- **Verdict:** partly verified
- **Confidence:** medium
- **Rests on:** official docs (openapi-generator generator list and Java docs; Gradle plugin portal page for org.openapi.generator 7.28.0; GraalVM Native Build Tools 1.1.20 docs and releases; Restish v2.3.0 README, docs and source at commit 79c3d885; Homebrew formula 2.3.0), vendor and project blogs (Quarkus Leyden, March 2026; JBang picocli/Æsh; Helidon benchmark, March 2025), JEP 483/514/515 text from search summaries only (the pages returned 403), the spike (hyperfine 2.0.0, 40 runs, GraalVM CE 25.6.5.1 / JDK 25.0.5.1, Temurin 25.0.5.1), and the advisor's re-run.
- **Untested:** absolute timings on an idle Mac mini under launchd, with agents running as separate OS users (both runs were under heavy VM load, so only the ratios hold). A real springdoc spec (`oneOf`, nullable fields) through the native build or Restish. A JVM CLI on HttpURLConnection, estimated at 150 to 200 ms per GET (110 to 150 ms with AOT) but not measured. Restish spec refresh after the service changes, and a shared Restish config across OS users. Native binary size reduction. Linux or cross-compiled native builds.

## Options compared

Spike run 3 timings, in ms. Absolute numbers are inflated by VM load; compare ratios.

| Approach | How generated | `--help` median / p95 | GET median / p95 | Build complexity | Maintenance status | License | Fit |
|---|---|---|---|---|---|---|---|
| JVM picocli CLI (Temurin 25) | openapi-generator Gradle plugin makes the client; commands hand-written | 169.5 / 180.1 | 636.9 / 667.7 | Low: plain Gradle | openapi-generator plugin 7.28.0 (Nov 2026); picocli 4.7.7 | Apache-2.0 (not verified here) / Apache-2.0 | Poor: the startup floor is paid on every call |
| JVM + AOT cache + C1/SerialGC | Same, plus a training run | 105.0 / 114.8 | 482.7 / 492.4 | Medium: the cache is tied to the exact classpath and must be rebuilt after every change; it fails on the GraalVM JDK's HotSpot | JEP 483/514, JDK 24/25 | GPL+CE | Poor: still about 35x native on the GET |
| Native picocli (path A) | Gradle: `openApiGenerate`, `compileJava`, `nativeCompile`; commands hand-written | 10.9 / 12.5 | 13.9 / 15.8 | Medium: GraalVM JDK on the build host, 31 to 37 s build, 2 GiB RSS, one `-H:Preserve` flag | Native Build Tools 1.1.20 (27 Nov 2026) | UPL/GPL+CE (GraalVM CE) | Good: the user's ideal, assembled rather than off the shelf |
| Go (oapi-codegen v2.9.0) | `go generate` makes the client; commands hand-written | 4.9 / 6.3 | 5.9 / 6.9 | Low: 0.5 s build, 8.6 MB | v2.9.0 (21 Nov); OpenAPI 3.1 support is "initial" | Not checked | Fastest, but a second language and toolchain beside a Java service |
| Restish 2.3.0 | Commands built at runtime from the cached spec | 18.7 / 20.0 | 28.7 / 30.1 | None: Homebrew bottle for arm64 | v2.3.0 (30 Jun 2026); last push 29 Sep 2026 | MIT | Good: zero code, and commands track the spec |
| openapi-generator `bash` | Generated Bash script around curl | Not measured | Not measured | Low | Docs updated Apr 2026 | Not confirmed here | Not tried; a Bash script is a weak base for structured output |
| Speakeasy / Stainless / Fern CLI | Hosted generators (Go Cobra, Go, Rust) | Not measured | Not measured | Vendor account and toolchain | Alpha, beta or early access | Commercial | Poor: early-stage paid services for a one-user homelab |

## Findings

1. **Of the OpenAPI CLI generators found, openapi-generator's is Bash only.** The `bash` generator "Generates a Bash client script based on cURL" and supports bearer and API-key auth. No picocli or Cobra generator is in its list. [official docs, openapi-generator.tech/docs/generators/bash, Apr 2026; generators.md]
2. **No OpenAPI-to-picocli generator exists.** The searches found only tools that use picocli to run a generator. [lookup, generators #10]
3. **The openapi-generator Gradle plugin generates clients, not CLIs.** It "allows generation of API client libraries (SDK generation), server stubs, documentation and configuration". Version 7.28.0 is the latest. [Gradle plugin portal, org.openapi.generator, Nov 2026]
4. **The `native` Java library uses `java.net.http` and Jackson.** [official docs, openapi-generator Java generator, Nov 2026]. In the spike it needed no extra dependencies beyond `jackson-databind-nullable`. [spike]
5. **Native Build Tools compiles the image from Gradle.** "`nativeCompile` triggers the generation of a native executable." It needs a GraalVM JDK, and Gradle toolchain matching "cannot always distinguish a GraalVM installation from a standard JDK." [official docs, Native Build Tools 1.1.20]
6. **Native images do not cross-compile.** Each build "depends on the local toolchain" and targets one OS and architecture. Community sources say cross-compilation is not supported. [official docs, GraalVM 25 native-image reference; GitHub issue oracle/graal#1446]. This does not matter here: the Mac mini can build its own binary.
7. **Restish turns an OpenAPI 3.0 or 3.1 spec into commands at runtime.** "Restish looks for an OpenAPI description through well-known locations and link relations, then caches the spec." The loader "handles OpenAPI 3.0 and 3.1 specifications" through libopenapi v0.35.0. [official docs and source, rest-sh/restish at 79c3d885]
8. **Restish supports token auth from the environment.** For example, `profiles.token.auth: {type: bearer, params: {token: env:...}}`. It also supports raw `-H` headers and external-tool helpers. [official docs, Restish authentication guide]
9. **Restish output suits agents.** With stdout not a TTY, it prints the pretty-printed body without headers. It supports `-o json|ndjson|yaml` and shorthand or jq filters. A 401 exits with code 4. [source, internal/cli/print.go; spike]
10. **Restish can expose one API under a fixed name.** Use a config entry (the name must not clash with a built-in command) or embed the Restish Go library with `SetCommandName`. [source, examples/example-cli/main.go]
11. **JVM startup mitigations help but do not close the gap.** Quarkus measured a small REST app at 370 ms on a plain JVM, 80 ms with Leyden and 17 ms as a native image. [Quarkus blog, March 2026, JDK 25]. JBang measured 228 ms for picocli on JDK 25 against 33 ms native. [JBang blog]. JEP 483 cut Spring PetClinic startup by 42%. [JEP 483 draft, via search summary]
12. **CRaC is not an option on macOS.** Azul's page contradicts itself on macOS, and the CRIU and Pause engines are Linux only. [Azul docs, crac-engines]
13. **The spike's JVM GET penalty comes mostly from `java.net.http.HttpClient`.** Building the client takes 177 ms, and the process lingers about 250 ms after `main`. An HttpURLConnection GET took 41.6 ms under the same load. [advisor re-run]. This makes the JVM-versus-native gap about 3x smaller than the spike says, but native still wins by about 10x.

## Spike

**What was built.**
- A hand-written OpenAPI 3.0.3 spec with `listJobs`, `getJob` and `pauseJob`, plus global bearer auth.
- A Python mock server on 127.0.0.1:18080.
- A Java CLI (`cli-java/`): openapi-generator 7.28.0 (`library=native`), picocli 4.7.7 with picocli-codegen, Jackson 2.20.1 and Native Build Tools 1.1.20.
- A Go CLI (`cli-go/`): oapi-codegen v2.9.0 with a hand-written `main`.
- A Restish 2.3.0 setup connected to the mock spec.

**Timings** (hyperfine 2.0.0, `-N`, 5 warmups, 40 runs, ms; run 3, load average 5 to 12):

| Variant | `--help` median | `--help` p95 | GET median | GET p95 | Advisor GET median (load 19 to 45) |
|---|---|---|---|---|---|
| curl baseline | – | – | 7.7 | 8.9 | 15.8 |
| JVM (Temurin 25) | 169.5 | 180.1 | 636.9 | 667.7 | 1012.8 |
| JVM via Gradle start script | – | – | 641.0 | 659.7 | – |
| JVM + AOT cache | 110.7 | 122.4 | 493.1 | 507.5 | 678.0 |
| JVM + AOT + C1 + SerialGC | 105.0 | 114.8 | 482.7 | 492.4 | – |
| Native (path A) | 10.9 | 12.5 | 13.9 | 15.8 | 26.7 |
| Go | 4.9 | 6.3 | 5.9 | 6.9 | 10.2 |
| Restish | 18.7 | 20.0 | 28.7 | 30.1 | 43.8 |

Peak RSS for `--help`: JVM 85 MiB, native 20 MiB, Go 10.5 MiB, Restish 30 MiB. Sizes: native 30.0 MiB, Go 8.6 MB, Restish 32 MB.

**Snags.**
1. In plugin 7.28.0, `inputSpec` and `outputDir` take `layout.projectDirectory.file(...)` and `layout.buildDirectory.dir(...)`, not Strings.
2. Jackson models failed at runtime in the native image. The fix is one build argument: `-H:+UnlockExperimentalVMOptions -H:Preserve=package=<model package>`.
3. picocli-codegen 4.7.7 emits `proxy-config.json`, which GraalVM 25 flags as deprecated. It is harmless for now.
4. The AOT cache fails on the GraalVM JDK's HotSpot (a `jdk.module.addmods` mismatch from JVMCI). It works on Temurin.
5. The JVM GET has about 250 ms of exit delay after `main`. It occurs only on the `java.net.http.HttpClient` send path. The root cause is unknown.

**Advisor's verdict per conclusion.**
1. Path A works end to end: holds.
2. A JVM CLI is too slow even with mitigations: partly. The direction holds, but `java.net.http` inflates the gap about 3x.
3. Go is fastest and generates only the client: holds.
4. Restish needs no code and is a zero-build fallback: holds.
5. Snag 5 has no known root cause: partly. It is narrowed to the `HttpClient` send path.
6. The AOT cache works on Temurin 25: holds.

**Reproduce.**
```
S=<spikes>/openapi-native-cli
G=$S/tools/graal/graalvm-community-25.6.5.1+2.1/Contents/Home
python3 -I $S/mock/server.py $S/api/openapi.yaml &
cd $S/cli-java && JAVA_HOME=$G GRAALVM_HOME=$G gradle --no-daemon \
  -Dorg.gradle.java.installations.paths=$G -Dorg.gradle.java.installations.auto-download=false \
  clean installDist nativeCompile
ls build/install/cp-cli/lib/*.jar | tr '\n' ':' > $S/cp.classpath
cd $S/cli-go && GOPATH=$S/tools/gopath GOMODCACHE=$S/tools/gopath/pkg/mod GOCACHE=$S/tools/gopath/cache \
  go generate ./... && go build -o cp .
RSH_CONFIG_DIR=$S/restish-home/config RSH_CACHE_DIR=$S/restish-home/cache CP_TOKEN=spike-token \
  $S/tools/restish/restish api connect cp http://127.0.0.1:18080 --spec http://127.0.0.1:18080/openapi.yaml \
  --yes 'prompt.credentials.bearerAuth.token: env:CP_TOKEN'
$S/bench.sh   # check `uptime` first: load skews everything
```

## Sources

- openapi-generator, Bash generator docs, official docs, OpenAPITools, Apr 2026: https://openapi-generator.tech/docs/generators/bash
- openapi-generator, generator list, official repo docs: https://github.com/openapitools/openapi-generator/blob/master/docs/generators.md
- openapi-generator, Java generator docs, official docs, Nov 2026: https://openapi-generator.tech/docs/generators/java/
- org.openapi.generator 7.28.0, Gradle plugin portal, Nov 2026: https://plugins.gradle.org/plugin/org.openapi.generator
- GraalVM Native Build Tools 1.1.20, official docs and releases, Nov 2026: https://graalvm.github.io/native-build-tools/latest/gradle-plugin.html, https://github.com/graalvm/native-build-tools/releases
- GraalVM native-image reference, official docs, GraalVM 25: https://www.graalvm.org/latest/reference-manual/native-image/
- GraalVM cross-compilation issue, GitHub issue: https://github.com/oracle/graal/issues/1446
- picocli on GraalVM, official docs, picocli 4.7.7 header: https://picocli.info/picocli-on-graalvm.html
- Restish v2.3.0, release and repo metadata, rest-sh, 30 Jun 2026: https://github.com/rest-sh/restish
- Restish Homebrew formula 2.3.0, package index: https://formulae.brew.sh/api/formula/restish.json
- danielgtaylor/openapi-cli-generator, README (superseded by Restish), MIT: https://github.com/danielgtaylor/openapi-cli-generator
- oapi-codegen v2.8.0 to v2.9.0, release notes: https://github.com/oapi-codegen/oapi-codegen/releases
- ogen v1.25.0, release notes: https://github.com/ogen-go/ogen/releases
- Speakeasy CLI generation, vendor docs: https://www.speakeasy.com/docs/cli-generation/create-cli.md
- Fern CLI generator, vendor blog, June 2026: https://buildwithfern.com/post/generate-cli-from-openapi-spec
- JEP 483, 514 and 515, OpenJDK, JDK 24/25 (text from search summaries; pages returned 403): https://openjdk.org/jeps/483, https://openjdk.org/jeps/514, https://openjdk.org/jeps/515
- Quarkus on Leyden, blog, Quarkus, March 2026: https://quarkus.io/blog/leyden-2/
- JBang picocli to Æsh, blog, JBang: https://www.jbang.dev/learn/from-picocli-to-sh-how-porting-jbang-s-cli-made-everything-better/
- Helidon Leyden vs Native Image vs CRaC, blog, Daniel Kec, Mar 2025: https://danielkec.github.io/blog/helidon/leyden/native-image/crac/2025/03/07/helidon-aot.html
- Azul CRaC engines, vendor docs, undated: https://docs.azul.com/core/crac/crac-engines
- Spike and advisor re-run, this Mac, 2026-11-28: `<spikes>/openapi-native-cli` (`results/help.json`, `results/get.json`)
