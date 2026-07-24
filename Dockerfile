# syntax=docker/dockerfile:1

# ---------------------------------------------------------------------------
# Stage 1 "build": instala dependências e gera o build de produção do Angular
# ---------------------------------------------------------------------------
# Observação: o Angular CLI 22 exige Node >= 22 (ver "engines" em
# @angular/cli/package.json). Por isso usamos node:22-alpine em vez de
# node:20-alpine — ajuste esta tag caso troque a versão do Angular no seu
# próprio projeto.
FROM node:22-alpine AS build

WORKDIR /app

# Copia apenas os manifestos primeiro para aproveitar o cache de camadas do
# Docker: a camada de `npm ci` só é invalidada quando package*.json mudam.
COPY package.json package-lock.json ./
RUN npm ci

# Copia o restante do código-fonte e executa o build de produção.
COPY . .
RUN npm run build

# ---------------------------------------------------------------------------
# Stage 2 "runtime": serve os arquivos estáticos com Nginx
# ---------------------------------------------------------------------------
FROM nginx:1.27-alpine AS runtime

# A imagem oficial nginx:alpine já roda o processo master como root (exigido
# para abrir a porta 80 e gerenciar os workers), mas os processos worker que
# de fato atendem as requisições já sobem com o usuário sem privilégios
# "nginx" definido na própria imagem. Por isso não é necessário (nem trivial)
# criar um usuário customizado aqui: a superfície de risco já é reduzida
# pela própria imagem base.

# Remove o conteúdo padrão de exemplo do Nginx.
RUN rm -rf /usr/share/nginx/html/*

# Copia o build gerado no stage anterior. O Angular 22 (builder
# @angular/build:application) gera a saída em dist/<nome-do-projeto>/browser
# — neste template o projeto se chama "app", então o caminho é dist/app/browser.
# Se você renomear o projeto Angular, ajuste este caminho de acordo.
COPY --from=build /app/dist/app/browser /usr/share/nginx/html

# Configuração customizada do Nginx com fallback de rotas para SPA.
COPY nginx.conf /etc/nginx/conf.d/default.conf

EXPOSE 80

# Healthcheck simples via wget (já disponível no busybox da imagem alpine),
# batendo no endpoint /healthz definido em nginx.conf.
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD wget --quiet --tries=1 --spider http://127.0.0.1:80/healthz || exit 1

CMD ["nginx", "-g", "daemon off;"]
