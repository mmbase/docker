ARG REGISTRY=ghcr.io/
ARG TAG=latest

FROM ${REGISTRY}mmbase/env:${TAG}

ENV TOMCAT_VERSION=9.0.125
 # Same as in official tomcat image, referred to in server.xml
ENV TOMCAT_MAJOR=9

ENV JAVA_MAIL_VERSION=1.6.2
ENV JAVA_ACTIVATION=1.2.0

ARG CI_COMMIT_REF_NAME
ARG CI_COMMIT_SHA
ARG CI_COMMIT_TITLE
ARG CI_COMMIT_TIMESTAMP

ENV CATALINA_BASE=/catalina-base
ENV CATALINA_HOME=/tomcat

#ENV org.apache.tomcat.util.digester.PROPERTY_SOURCE=org.apache.tomcat.util.digester.Digester$EnvironmentPropertySource.

# /usr/bin/pebble (Canonical's service manager, a Go binary) comes with the ubuntu base image, but isn't used:
# tomcat is started by its own scripts. Removed, so that it doesn't bring CVEs of Go (e.g. CVE-2026-97044) into the image.
RUN apt-get update && apt-get -y upgrade && apt-get -y install inotify-tools unzip apache2-utils psmisc curl && \
    apt-get clean && rm -rf /var/cache/apt/lists && \
    rm -rf /usr/bin/pebble /var/lib/pebble

# We want to split off catalina base, default it's catalina_home
ADD catalina_base ${CATALINA_BASE}/

RUN cd / && curl https://archive.apache.org/dist/tomcat/tomcat-9/v$TOMCAT_VERSION/bin/apache-tomcat-$TOMCAT_VERSION.tar.gz | tar zxf - && \
    ln -s apache-tomcat-$TOMCAT_VERSION ${CATALINA_HOME} && \
    rm -rf ${CATALINA_HOME}/webapps.dist && \
    (cd ${CATALINA_HOME} && rm -rf temp && rm -rf logs) && \
    chmod -R g+r ${CATALINA_HOME}/conf && \
    chmod g+x ${CATALINA_HOME}/conf && \
    chmod -R o=g ${CATALINA_HOME}/ && \
    curl https://repo1.maven.org/maven2/com/sun/mail/javax.mail/${JAVA_MAIL_VERSION}/javax.mail-${JAVA_MAIL_VERSION}.jar -o ${CATALINA_HOME}/lib/javax.mail-$JAVA_MAIL_VERSION.jar

# some files which might be needed during build
COPY --parents clustering sed /tmp/




# Determine the java major version from the JVM itself, so this doesn't depend on the JAVA_MAJOR build arg being passed.
# The virtual thread executor can only be declared on java >= 21 (it fails to start otherwise). Which executor is
# actually used is decided at runtime via TOMCAT_EXECUTOR (see setenv.sh).
RUN set -e; \
    JV=$(java -version 2>&1 | awk -F[\".] '/version/ {print ($2 == 1 ? $3 : $2)}'); \
    echo "Java major version: ${JV}"; \
    if [ "$JV" -ge "9" ] ; then \
       echo "Downloading activation for java 9 or higher" && \
       curl -sf https://repo1.maven.org/maven2/com/sun/activation/javax.activation/${JAVA_ACTIVATION}/javax.activation-${JAVA_ACTIVATION}.jar -o ${CATALINA_HOME}/lib/javax.activation-${JAVA_ACTIVATION}.jar ; \
    else \
       echo "No need for activation"; \
    fi; \
    if [ "$JV" -ge "21" ] ; then \
       echo "Declaring virtual thread executor" && \
       sed -E -i -f /tmp/sed/executor-virtual-threads.sed  ${CATALINA_BASE}/conf/server.xml ; \
    fi


EXPOSE 8080 8000
WORKDIR $CATALINA_BASE

ENV HISTFILE=/data/.bash_history
ENV PSQL_HISTORY=/data/.pg_history
#ENV PSQL_EDITOR=/usr/bin/vi
ENV LESSHISTFILE=/data/.lesshst


ENTRYPOINT ["/catalina-base/bin/start.sh"]

LABEL org.opencontainers.image.authors="michiel@mmbase.org"
LABEL org.opencontainers.image.description="MMBase environment with (an empty) tomcat"



RUN useradd -u 10001 mmbase

RUN echo Catalina base: ${CATALINA_BASE} && \
  chmod -R o-w ${CATALINA_BASE} && \
  chmod -R g=o ${CATALINA_BASE} && \
  mkdir -p  ${CATALINA_BASE}/conf/Catalina/localhost && \
  chmod 755 ${CATALINA_BASE}/conf/Catalina/localhost && \
  for directory in 'webapps' 'work'; do \
      mkdir -p ${CATALINA_BASE}/$directory ; \
  done && \
  chmod 755 ${CATALINA_BASE}/webapps && \
  mkdir -p /data/logs && \
  chmod 2775 /data /data/logs /work && \
  chown mmbase:mmbase /data /data/logs /work && \
  (cd ${CATALINA_BASE} && ln -s /data/logs logs && rm -rf work && ln -s /work work) && \
  sed -E -i "s|^(tomcat.util.scan.StandardJarScanFilter.jarsToScan[ \t]*=)(.*)$|\1${JARS_TO_SCAN}|g"  ${CATALINA_BASE}/conf/catalina.properties && \
  mkdir ${CATALINA_BASE}/lib && \
  (echo "mmbase/tomcat git version=${CI_COMMIT_SHA}\t${CI_COMMIT_REF_NAME}\t${CI_COMMIT_TIMESTAMP}\t${CI_COMMIT_TITLE}") >> /DOCKER.BUILD && \
  (echo -n "mmbase/tomcat build time=" ; date -Iseconds) >> /DOCKER.BUILD



USER mmbase

# The onbuild commands to install the application when this image is overlaid

ONBUILD USER root

ONBUILD ARG PROJECT_VERSION
ONBUILD ARG NAME
ONBUILD ARG CONTEXT
ONBUILD ENV CONTEXT=${CONTEXT}

# Link to use in 404 page of tomcat
ONBUILD ARG DOCLINK
ONBUILD ENV DOCLINK=${DOCLINK}


ONBUILD ARG JARS_TO_SCAN="taglibs-*, \
svg*.jar,\
flag-icon*.jar,\
mmbase-*.jar,\
oscache-*"

ONBUILD ARG CLUSTERING
ONBUILD ARG AJP
ONBUILD ARG COPY_TESTS
ONBUILD ARG CI_COMMIT_REF_NAME
ONBUILD ARG CI_COMMIT_SHA
ONBUILD ARG CI_COMMIT_TITLE
ONBUILD ARG CI_COMMIT_TIMESTAMP

# The war is bind mounted (not ADD-ed), so that it is not in a layer of the image too: only the unpacked
# application is. With ADD, the war was in the image twice (packed and unpacked), which made every push about
# twice as large. Mounted outside /tmp, because of the 'rm -rf /tmp/*' below. Needs BuildKit (or kaniko >= 1.28).
ONBUILD RUN --mount=type=bind,source=target,target=/build/target (\
     wars=$(ls /build/target/*${PROJECT_VERSION}.war) && \
     if [ $(echo "$wars" | wc -l) -ne 1 ] ; then echo "Expected exactly one war for ${PROJECT_VERSION} in target/: $wars" ; exit 1 ; fi && \
     ls -lag "$wars" && \
     if [ -z "$CONTEXT" ] ; then \
        CONTEXT=ROOT; \
     fi && \
     cd ${CATALINA_BASE}/webapps && \
     mkdir -p ${CONTEXT} && \
     chmod 755 ${CONTEXT} && \
     cd ${CONTEXT} && \
     unzip -q "$wars" && \
     mv WEB-INF/data/* /data/ 2>/dev/null ; \
     rm WEB-INF/data -rf && \
     ln -s /data WEB-INF/data && \
     if [ "$CLUSTERING" = "true" ] ; then  \
         sed -E -i -f /tmp/sed/add-cluster.sed  ${CATALINA_BASE}/conf/server.xml && \
         if [ "$COPY_TESTS" = "true" ] ; then cp /tmp/clustering/test-clustering.jspx .; fi ; \
     fi && \
     if [ "$AJP" = "true" ] ; then  \
         sed -E -i -f /tmp/sed/add-ajp.sed  ${CATALINA_BASE}/conf/server.xml ; \
     fi && \
     rm -rf /tmp/* \
     )


ONBUILD LABEL version="${PROJECT_VERSION}"

# We need regular security patches. E.g. on every build of the application
ONBUILD RUN apt-get update && apt-get -y upgrade && \
  apt-get clean && rm -rf /var/lib/apt/lists/* && \
  ( if [ "$JARS_TO_SCAN" != 'UNSET' ] ; then sed -E -i "s|^(tomcat.util.scan.StandardJarScanFilter.jarsToScan[ \t]*=)(.*)$|\1${JARS_TO_SCAN}|g"   ${CATALINA_BASE}/conf/catalina.properties ; fi ) && \
  (echo "${NAME} version=${PROJECT_VERSION}") >> /DOCKER.BUILD && \
  (printf '%s git version=%s\t%s\t%s\t%s\n' "${NAME}" "${CI_COMMIT_SHA}" "${CI_COMMIT_REF_NAME}" "${CI_COMMIT_TIMESTAMP}" "${CI_COMMIT_TITLE}") >> /DOCKER.BUILD && \
  (echo -n "${NAME} build time=" ; date -Iseconds) >> /DOCKER.BUILD





ONBUILD USER mmbase

