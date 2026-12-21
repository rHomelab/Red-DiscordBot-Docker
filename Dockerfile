FROM python:3.15-slim-trixie AS without_jre

ARG DEBIAN_FRONTEND=noninteractive \
   RED_UID=1024 \
   RED_GID=1024

ENV PYTHONUNBUFFERED=1 \
   PIP_DISABLE_PIP_VERSION_CHECK=1 \
   RED_HOME=/redbot \
   RED_USER=reduser

ENV PATH="${RED_HOME}/.local/bin:${PATH}"

RUN groupadd -r -g $RED_GID ${RED_USER} && \
   useradd -rm -g $RED_GID -u ${RED_UID} -d ${RED_HOME} ${RED_USER} && \
   mkdir -pv ${RED_HOME}/data ${RED_HOME}/.config && \
   ln -sv ${RED_HOME}/data ${RED_HOME}/.config/Red-DiscordBot && \
   chown -Rv ${RED_USER}:${RED_USER} $RED_HOME

# Keep extra apt caches to speed up subsequent builds
RUN rm -f /etc/apt/apt.conf.d/docker-clean; echo 'Binary::apt::APT::Keep-Downloaded-Packages "true";' > /etc/apt/apt.conf.d/keep-cache

# redbot-update looks for its binary in sysconfig's default scripts dir (/usr/local/bin),
# not the --user one, so Red crashes on start whenever an update is available.
# Symlink it so the lookup succeeds.
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
   --mount=type=cache,target=/var/lib/apt,sharing=locked \
   --mount=type=cache,target=${RED_HOME}/.cache/pip,sharing=locked,uid=${RED_UID},gid=${RED_GID} \
   --mount=type=bind,source=redbot/requirements.txt,target=${RED_HOME}/requirements.txt \
   apt update && \
   apt --no-install-recommends -y install build-essential git units tini && \
   su $RED_USER -c "python -m pip install --user -r ${RED_HOME}/requirements.txt" && \
   ln -sfv ${RED_HOME}/.local/bin/redbot-update /usr/local/bin/redbot-update && \
   apt remove -y build-essential && \
   apt autoremove -y

COPY --chmod=755 redbot/*.sh ${RED_HOME}/

VOLUME ["${RED_HOME}/data"]

ENTRYPOINT ["/usr/bin/tini", "--", "/redbot/entrypoint.sh"]

FROM without_jre AS with_jre

COPY --from=eclipse-temurin:21-jre /opt/java/openjdk /opt/java/openjdk
ENV JAVA_HOME=/opt/java/openjdk
ENV PATH="${JAVA_HOME}/bin:${PATH}"
