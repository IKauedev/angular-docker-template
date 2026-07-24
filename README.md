# angular-docker-template

Template de referência para **dockerizar aplicações Angular** e servi-las em
produção através do **Nginx**, com build multi-stage, `docker-compose` para
uso local e um pipeline de CI no GitHub Actions que valida o build da imagem.

Este repositório contém uma aplicação Angular mínima (gerada com o Angular
CLI) apenas como exemplo funcional. A ideia é que você use a estrutura de
Docker/CI daqui e substitua o código-fonte da aplicação pelo do seu próprio
projeto Angular.

## Estrutura de pastas

```
.
├── .github/
│   └── workflows/
│       └── docker-build.yml   # Pipeline de CI: valida o build da imagem Docker
├── public/                    # Assets estáticos (favicon, etc.)
├── src/                       # Código-fonte da aplicação Angular
│   ├── app/
│   ├── index.html
│   ├── main.ts
│   └── styles.css
├── angular.json                # Configuração do workspace Angular
├── package.json
├── Dockerfile                  # Build multi-stage (Node -> Nginx)
├── docker-compose.yml          # Orquestração local (build + porta 8080)
├── nginx.conf                  # Configuração do Nginx (fallback de rotas SPA)
├── .dockerignore
├── .gitignore
├── LICENSE                      # MIT
└── README.md
```

## Pré-requisitos

- [Docker](https://docs.docker.com/get-docker/) (Engine 24+ recomendado)
- [Docker Compose](https://docs.docker.com/compose/) (plugin `docker compose`, já incluso no Docker Desktop)
- Node.js 22+ e npm apenas se você quiser rodar a aplicação **fora** de container (`npm start`)

Não é necessário ter Node.js instalado localmente para buildar ou rodar a
imagem Docker — tudo é resolvido dentro do container.

## Como funciona o Dockerfile

O `Dockerfile` usa build multi-stage:

1. **Stage `build`** (`node:22-alpine`): instala as dependências com
   `npm ci` e roda `npm run build` (build de produção do Angular). A saída
   fica em `dist/app/browser` (padrão do builder `@angular/build:application`
   usado pelo Angular 22 — se você renomear o projeto no `angular.json`,
   ajuste esse caminho no `Dockerfile`).
2. **Stage `runtime`** (`nginx:1.27-alpine`): copia apenas os arquivos
   estáticos gerados no stage anterior para `/usr/share/nginx/html` e usa o
   `nginx.conf` customizado deste repositório para servir a aplicação,
   incluindo fallback de rotas para SPA (`try_files $uri $uri/ /index.html;`).

O resultado é uma imagem final enxuta, sem Node.js, sem `node_modules` e sem
código-fonte — apenas os artefatos estáticos de build e o Nginx.

Um `HEALTHCHECK` está configurado usando `wget` contra o endpoint
`/healthz` exposto pelo `nginx.conf`.

## Build manual da imagem

```bash
docker build -t angular-docker-template:local .
```

Para rodar o container manualmente após o build:

```bash
docker run --rm -p 8080:80 angular-docker-template:local
```

A aplicação ficará disponível em [http://localhost:8080](http://localhost:8080).

## Rodando com Docker Compose

```bash
docker compose up --build
```

Isso builda a imagem a partir do `Dockerfile` local e sobe o serviço `app`,
expondo a porta `8080` do host para a porta `80` do container (onde o Nginx
escuta). O serviço é configurado com `restart: unless-stopped` e possui
`healthcheck` próprio.

Para parar:

```bash
docker compose down
```

## Como customizar para o seu próprio projeto Angular

1. Substitua o conteúdo de `src/`, `public/`, `angular.json` e `package.json`
   pelos do seu projeto Angular real (ou rode `ng new` por cima, mantendo os
   arquivos de infraestrutura Docker/CI descritos aqui).
2. Se o nome do seu projeto no `angular.json` não for `app`, atualize o
   caminho de `COPY --from=build /app/dist/app/browser ...` no `Dockerfile`
   para o novo caminho de saída (`dist/<nome-do-projeto>/browser`).
3. Se sua aplicação Angular consumir uma API própria, você pode adicionar um
   novo serviço (ex.: `api`) ao `docker-compose.yml`, colocando `app` e `api`
   na mesma rede Docker customizada — há um exemplo comentado no próprio
   arquivo.
4. Ajuste `nginx.conf` caso precise de regras adicionais (proxy reverso para
   uma API, headers de segurança, cache diferenciado, etc.).
5. Revise a versão da imagem `node` usada no stage de build do `Dockerfile`
   caso sua versão do Angular CLI exija uma versão diferente do Node.js (o
   Angular costuma documentar a versão mínima exigida no changelog de cada
   major).

## Pipeline de CI (GitHub Actions)

O workflow em `.github/workflows/docker-build.yml` roda automaticamente em:

- `push` para a branch `main`
- `pull_request` direcionado à branch `main`

Ele executa os passos:

1. Checkout do repositório.
2. Configuração do Docker Buildx.
3. `docker build` da imagem definida no `Dockerfile`, usando cache do
   GitHub Actions (`type=gha`) para acelerar builds subsequentes.

Esse pipeline **não** publica a imagem em nenhum registro (Docker Hub, GHCR,
etc.) — o objetivo é apenas garantir, de forma contínua, que o `Dockerfile`
continua buildando com sucesso. Para publicar a imagem em um registro, basta
estender o job adicionando `login-action` do registro desejado e trocando
`push: false` por `push: true` (mais as tags apropriadas).

## Licença

Este projeto está licenciado sob a licença MIT — veja o arquivo
[LICENSE](./LICENSE) para mais detalhes.
