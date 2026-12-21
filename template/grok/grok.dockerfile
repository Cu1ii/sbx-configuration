# syntax=docker/dockerfile:1

FROM docker.io/sbx/grok:latest AS grok-src
FROM docker.io/sbx/shell:latest

# 1. 直接复用官方 sbx/grok 镜像里的 ~/.grok 目录（sbx/shell 底座已自带 agent 用户及 ~/.local/bin PATH）
COPY --from=grok-src --chown=agent:agent /home/agent/.grok /home/agent/.grok
RUN mkdir -p /home/agent/.local/bin \
    && ln -sf /home/agent/.grok/bin/grok /home/agent/.local/bin/grok \
    && chown -R agent:agent /home/agent/.local

USER agent
WORKDIR /home/agent/workspace

# 2. 构建期校验
RUN grok --version

# 3. v3 workload 规范要求的启动入口与默认参数
ENTRYPOINT ["grok"]
CMD ["--yolo", "--no-auto-update"]

