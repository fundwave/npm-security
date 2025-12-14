FROM node:22-alpine

RUN apk update && apk add --no-cache jq && rm -rf /var/cache/apk/*

RUN mkdir -p /home/node/test
RUN chown -R node:node /home/node/test

WORKDIR /home/node/test

COPY checksums/ /home/node/test/checksums/
COPY patterns/ /home/node/test/patterns/
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

COPY check_cves.sh /check_cves.sh
RUN chmod +x /check_cves.sh

USER node

ENTRYPOINT ["sh", "/entrypoint.sh"]