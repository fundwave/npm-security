FROM node:22-alpine

RUN mkdir -p /home/node/test
RUN chown -R node:node /home/node/test

WORKDIR /home/node/test

COPY checksums/ /home/node/test/checksums/
COPY patterns/ /home/node/test/patterns/
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

USER node

ENTRYPOINT ["sh", "/entrypoint.sh"]