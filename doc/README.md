# 项目文档

业务文档按模块归档，跨模块能力放在 `common/`。各目录的 `README.md` 是该主题的入口。

## 业务模块

| 模块 | 内容 |
| --- | --- |
| [UPM 用户权限中心](upm/README.md) | 租户、应用、组织、角色、字段配置、登录和 SSO |
| [Flow 工作流](flow/README.md) | 流程设计、审批中心、动态办理人和请假示例 |
| [Shortlink 短链](shortlink/README.md) | 域名、命名空间、号段、有效期和系统调用 |
| [Notice 通知](notice/README.md) | 站内消息、SMTP、邮件模板和持久化发送任务 |
| [File 文件服务](file/README.md) | 本地及 RustFS/S3、分片续传、预签名和外部 API |

## 公共能力

- [公共能力索引](common/README.md)
- [行与列数据权限接入](common/DATA_PERMISSION.md)
- [分布式锁与限流](common/DISTRIBUTED_CONTROL.md)
- [后端消息国际化](common/backend-i18n.md)

## 架构与部署

- [架构、模块边界与依赖约定](architecture/README.md)
- [Docker 部署与升级](../docker/README.md)
- [数据库脚本执行说明](../sql/README.md)
- [已有库增量迁移](../sql/migration/README.md)

## 文档维护

- 模块设计、配置、接入示例和规划放在对应目录。涉及多个模块的公共接入方式统一放在 `common/`。
- 同一功能维护一份正文，其他入口使用链接。调整正文位置时同步更新项目 README、模块索引和相关迁移说明。
- 在内容中说明功能是已实现还是规划中。
