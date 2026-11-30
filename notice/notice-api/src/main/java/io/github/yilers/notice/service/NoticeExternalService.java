package io.github.yilers.notice.service;

import io.github.yilers.notice.request.ExternalMailRequest;
import io.github.yilers.notice.request.ExternalMessageRequest;

/** 外部通知提交契约，由已完成机器认证的入口调用。 */
public interface NoticeExternalService {
    /** 使用凭证获准的 SMTP 配置提交邮件任务。 */
    Long sendMail(ExternalMailRequest request);

    /** 根据已授权入口提交定向通知或全员公告。 */
    Long publishMessage(ExternalMessageRequest request, boolean all);
}
