# Prueba técnica DevOps - Craftech

| Carpeta | Contenido |
|---|---|
| [prueba-1](prueba-1/README.md) | Diagrama de red en AWS y su explicación |
| [prueba-2](prueba-2/README.md) | Django + React + PostgreSQL con Docker Compose |
| [prueba-3](prueba-3/README.md) | nginx con pipeline de CI/CD (GitHub Actions) |

---

## Prueba 1: Diagrama de red

### Consigna

Diseñar el diagrama de red de una aplicación web en AWS o GCP y explicar en media a una página las decisiones tomadas. La arquitectura debe soportar:

- Cargas variables.
- Alta disponibilidad.
- Frontend en JavaScript.
- Backend con una base de datos relacional y una no relacional.
- Consumo de dos microservicios externos.
- Uso de soluciones distribuidas.

### Solución

![Diagrama de red](prueba-1/diagrama.svg)

**[Ver el detalle de la arquitectura →](prueba-1/README.md)**

---

## Prueba 2: Deployment Django + React

### Consigna

Dockerizar una aplicación con backend en Django y frontend en React, paso a paso:

1. Crear el Dockerfile del backend.
2. Crear el Dockerfile del frontend.
3. Definir un único `docker-compose.yml` en `prueba-2/` que levante todos los servicios juntos.
4. Justificar cómo se armó el deployment (supervisor, scripts, Docker Compose, Kubernetes, etc.).
5. Documentar cómo levantar la aplicación en local, cómo desplegarla en la nube y las decisiones tomadas.

### Solución

Tres contenedores (PostgreSQL, Django y React servido por nginx) que se levantan con un solo comando: `docker compose up --build`. El desafío adicional corre lo mismo en un cluster de Kubernetes local con kind (`k8s/up.ps1` en Windows, `k8s/up.sh` en Linux y macOS) y se probó también en un cluster EKS de AWS.

**[Ver instrucciones, despliegue en AWS y decisiones →](prueba-2/README.md)**

---

## Prueba 3: CI/CD con nginx

### Consigna

Automatizar el despliegue de un nginx, paso a paso:

1. Crear el Dockerfile de nginx con su `index.html`.
2. Armar un pipeline que se dispare automáticamente cuando cambie el `index.html`.
3. Construir la nueva imagen Docker.
4. Actualizar el servicio en la plataforma elegida.
5. Documentar el pipeline, cómo replicar el entorno y por qué se eligieron las herramientas.

### Solución

GitHub Actions construye la imagen, la publica en GHCR con el SHA del commit como tag y un runner self-hosted la despliega con Docker Compose: un push a `main` va a staging y un tag de release va a production, con rollback manual a cualquier versión anterior.

**[Ver pipeline, réplica del entorno y rollback →](prueba-3/README.md)**

---

## Herramientas utilizadas

| Área | Herramientas |
|---|---|
| Control de versiones y CI/CD | Git, GitHub, GitHub Actions, GitHub Container Registry (GHCR), runner self-hosted |
| Contenedores | Docker Desktop, Docker Compose, nginx, gunicorn |
| Aplicación | Django, React, PostgreSQL |
| Kubernetes | kind, kubectl, Helm, Traefik, Kustomize, Lens |
| Observabilidad (opcional en kind) | Prometheus, Grafana, Loki y Grafana Alloy, instalados con charts de Helm |
| Infraestructura como código | Terraform, módulos de la comunidad `terraform-aws-modules` (VPC, EKS y RDS) |
| AWS (demo desplegada) | AWS CLI, EKS, EC2, RDS, ECR, VPC con NAT Gateway, Elastic Load Balancing, AWS Budgets |
| AWS (diseño de la Prueba 1) | Route 53, CloudFront, WAF, S3, ECS Fargate, RDS Multi-AZ, DynamoDB, Secrets Manager, AWS Pricing Calculator |
| Documentación y diagramas | draw.io, Markdown, ScreenToGif |
| Entorno de trabajo | Windows 11, PowerShell, Git Bash, Visual Studio Code |

---

## Uso de IA

Usé IA durante toda la prueba como apoyo. Mi rol fue decidir qué construir, revisar cada propuesta, probarla y aprobar los cambios y los gastos: no acepté nada sin ejecutarlo y verlo funcionar. Además de lo obligatorio, resolví por iniciativa propia los desafíos adicionales de las tres pruebas.

### Herramientas
- **Claude Code** (modelos Claude Sonnet 5.5 y Opus 5.5): explicación de conceptos, redacción de borradores, ejecución de comandos de verificación y diagnóstico de errores.
- **Skills:** ninguna específica.
- **Herramientas que se ejecutaron en mi máquina con mi aprobación:** Docker, kind, kubectl, Helm (con los charts de Prometheus, Grafana, Loki y Alloy), Terraform, AWS CLI, Lens y ScreenToGif (instalados con winget). Para generar el SVG animado de la pipeline se usó un script de Node.

### MCPs
- **claude-mem:** memoria entre sesiones de trabajo.
- **Claude in Chrome:** intento de revisar el diagrama en draw.io (la revisión final fue manual).

### Prompts (síntesis)
- Interpretar los requisitos de cada prueba y priorizarlos según el plazo.
- Explicar los conceptos antes de decidir: nginx, imágenes y registry, runner self-hosted, rollback, redes en AWS (VPC, subredes, NAT), RDS Multi-AZ y Fargate.
- Diagnosticar errores a partir de la salida de la terminal.
- Revisar el diagrama de arquitectura con criterio de un perfil senior.
- Comparar alternativas de despliegue (EKS con Karpenter, k3s en EC2 y kind).
- Rehacer textos que me parecieron genéricos y pedir una estructura concreta para el README.
- Estimar costos con la calculadora de AWS: la IA proponía los parámetros y yo los cargaba y le mostraba capturas para revisar los números.
- Pedir un comando único por sistema operativo (Windows, Linux y macOS).
- Preguntar cómo gastar lo mínimo en AWS (pausar o destruir) antes de crear nada.

### Conceptos aplicados
Capas y caché de imágenes, build multi-stage, redes y volúmenes de Compose, healthchecks, proxy inverso con nginx y CORS, gunicorn frente al servidor de desarrollo, migraciones como Job aparte, Kubernetes (Deployment, Service, Ingress, Job y kustomize), manejo de Secrets, Terraform con módulos, credenciales temporales de AWS, costo fijo del NAT Gateway y del control plane de EKS, CI/CD, versionado de imágenes por SHA, ambientes y rollback, alta disponibilidad y subredes privadas, contenedores con usuario sin privilegios y observabilidad (métricas con Prometheus, logs con Loki y Alloy, y dashboards en Grafana).

### Qué decidí
- Priorizar los requisitos obligatorios y después sumar los desafíos adicionales.
- Resolver el adicional de la Prueba 2 con **kind**, que es lo que pide la consigna, y sumar AWS como demostración aparte.
- Que cada comando de ejecución funcione igual en Windows, Linux y macOS, pensando en quien evalúe el repositorio.
- Cuidar el crédito de AWS: destruir todo al terminar en vez de pausar (pausado, EKS y el NAT Gateway siguen cobrando) y usar un solo nodo.
- Usar `us-east-2`, porque la organización de mi cuenta de AWS bloquea las demás regiones.
- Dejar la observabilidad como un paso opcional y aparte del `up`, para no arriesgar lo que ya funcionaba, y no instalarla en la demo de AWS: el único nodo tiene unos 3 GiB de memoria y EKS no trae el driver de discos que necesita Loki.
- No poner credenciales ni secretos en el repositorio: el estado de Terraform y los archivos `.tfvars` quedan fuera, y el Secret de Kubernetes se genera al desplegar.

### Qué revisé y probé
- Levanté la Prueba 2 con Docker Compose y con kind, y en las dos probé registro e inicio de sesión.
- Probé el pipeline de la Prueba 3 de punta a punta: un push a `main` desplegó staging, el tag `v1.0.0` desplegó production y el rollback a una versión anterior lo lancé desde la consola con `gh`. En los tres casos el workflow terminó en verde y comprobé el resultado en `localhost:8081` y `localhost:8082`. Grabé yo los GIFs.
- Antes de crear nada en AWS se revisó el plan de Terraform. Después desplegué la Prueba 2 en EKS dos veces, la segunda con las imágenes ya achicadas, y en las dos verifiqué en el balanceador que la página cargaba y que el registro y el inicio de sesión funcionaban contra RDS. Saqué las capturas y grabé el GIF, y destruí todo. Comprobé servicio por servicio que no quedara nada cobrando (gasté menos de USD 3 en total) y dejé una alerta de presupuesto.
- Cargué yo la estimación de costos en la calculadora de AWS y revisé cada número.
- Probé la Prueba 2 desde una copia limpia de lo que se va a subir, con las imágenes construidas sin caché: Docker Compose, y kind con el comando de Windows y con el de Linux y macOS. En todos registré un usuario e inicié sesión.
- Antes de subir nada revisé que el repositorio no tuviera credenciales, claves de AWS ni mi mail: el estado de Terraform y los `.tfvars` quedan fuera.
- Instalé la observabilidad en kind y comprobé que Grafana entrara, que sus orígenes de datos (Prometheus y Loki) respondieran y que, después de usar la aplicación, aparecieran en Loki los logs reales del backend (los `POST` de login y registro) y en Prometheus los pods del namespace `craftech`.

### Qué detecté al revisar
- El README de la Prueba 1 era genérico: pedí que cada decisión y cada requisito estuvieran justificados, y se rehízo.
- En el README raíz había tablas por prueba que no cumplían con lo que quería; pedí la estructura *Consigna → Solución → detalle*.
- La estimación de RDS salía USD 40 más cara de lo esperado por dos opciones activadas sin querer (Proxy de RDS y Database Insights).
- Un valor de la estimación estaba en el campo equivocado del balanceador.
- El primer build del backend falló (faltaba `libc6-dev`) y lo corregí con el error real.
- Al probar la aplicación apareció una URL de la API en el README que devolvía 404.
- El primer despliegue en EKS se trabó: el grupo de nodos no arrancaba porque mi cuenta tiene el plan gratuito de AWS y no permite el tipo de instancia que se había elegido. Lo diagnostiqué con los errores del grupo de nodos y lo cambié por uno permitido.
- En Windows, Docker rechazaba el login a ECR por su almacén de credenciales; se resolvió usando una configuración temporal.
- Pedí sacar los comentarios explicativos del código y revisar que todo fuera coherente: eso detectó que los scripts de AWS dependían de un perfil que solo existe en mi máquina y que el costo estimado figuraba distinto en dos lugares.
- Pedí revisar qué se iba a subir al repositorio antes del push.
- Antes de sumar la observabilidad y achicar las imágenes, lo probé todo en una copia aparte del repositorio. Al instalar la observabilidad, Alloy falló porque su configuración duplicaba una variable de entorno que el chart ya define: la quité y volví a instalar. Medí el tamaño real de las imágenes (308 MB el backend y 36 MB el frontend) antes de escribirlo en el README, y repetí las pruebas de Compose, kind y AWS con los Dockerfiles nuevos.

### Fuentes
- Módulos de Terraform: [vpc](https://registry.terraform.io/modules/terraform-aws-modules/vpc/aws), [eks](https://registry.terraform.io/modules/terraform-aws-modules/eks/aws) y [rds](https://registry.terraform.io/modules/terraform-aws-modules/rds/aws), de `terraform-aws-modules` en el Terraform Registry. [Documentación de Terraform](https://developer.hashicorp.com/terraform/docs).
- Kubernetes: [kind](https://kind.sigs.k8s.io/), [Ingress](https://kubernetes.io/docs/concepts/services-networking/ingress/), [kustomize](https://kubectl.docs.kubernetes.io/references/kustomize/), [Helm](https://helm.sh/docs/), el [chart de Traefik](https://traefik.github.io/charts) y [Lens](https://k8slens.dev/).
- Observabilidad: el [chart kube-prometheus-stack](https://github.com/prometheus-community/helm-charts/tree/main/charts/kube-prometheus-stack), [Prometheus](https://prometheus.io/docs/introduction/overview/), [Grafana](https://grafana.com/docs/grafana/latest/), [Loki con Helm](https://grafana.com/docs/loki/latest/setup/install/helm/) y [Grafana Alloy](https://grafana.com/docs/alloy/latest/).
- AWS: [Amazon EKS](https://docs.aws.amazon.com/eks/latest/userguide/getting-started.html), [credenciales externas del CLI](https://docs.aws.amazon.com/cli/v1/userguide/cli-configure-sourcing-external.html), [políticas de control de servicio](https://docs.aws.amazon.com/organizations/latest/userguide/orgs_manage_policies_scps.html), [precios de EKS](https://aws.amazon.com/eks/pricing/), [precios de VPC y NAT Gateway](https://aws.amazon.com/vpc/pricing/) y la [calculadora de precios](https://calculator.aws/).
- Contenedores: [Docker Compose](https://docs.docker.com/compose/) y [builds multi-stage](https://docs.docker.com/build/building/multi-stage/).
- Aplicación: [Django con gunicorn](https://docs.djangoproject.com/en/stable/howto/deployment/wsgi/gunicorn/) y el [módulo proxy de nginx](https://nginx.org/en/docs/http/ngx_http_proxy_module.html).
- CI/CD: [GitHub Actions](https://docs.github.com/actions) y [GitHub Container Registry](https://docs.github.com/packages/working-with-a-github-packages-registry/working-with-the-container-registry).
