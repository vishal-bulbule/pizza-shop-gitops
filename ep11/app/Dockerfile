FROM nginxinc/nginx-unprivileged:1.27-alpine

ARG APP_VERSION=1.0.0

COPY nginx.conf /etc/nginx/conf.d/default.conf
RUN sed -i "s/APP_VERSION/${APP_VERSION}/" /etc/nginx/conf.d/default.conf

COPY public/ /usr/share/nginx/html/

EXPOSE 8080
