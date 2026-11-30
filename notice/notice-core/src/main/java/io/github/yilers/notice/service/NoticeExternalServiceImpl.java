package io.github.yilers.notice.service;

import io.github.yilers.auth.api.ApiCallerContext;
import io.github.yilers.notice.i18n.NoticeMessageCode;
import io.github.yilers.notice.model.NoticeTypes.ContentType;
import io.github.yilers.notice.model.NoticeTypes.MessageType;
import io.github.yilers.notice.request.ExternalMailRequest;
import io.github.yilers.notice.request.ExternalMessageRequest;
import io.github.yilers.notice.request.MailSaveRequest;
import io.github.yilers.notice.request.MessageSaveRequest;
import io.github.yilers.notice.support.NoticeSupport;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.stereotype.Service;

import java.util.List;
import java.util.function.Supplier;

import static io.github.yilers.notice.support.NoticeSupport.require;
import static io.github.yilers.notice.support.NoticeSupport.tenant;
import static io.github.yilers.notice.support.NoticeSupport.text;

/** 调用凭证范围、请求边界和任务提交，投递继续由已有通知任务处理。 */
@Service
@RequiredArgsConstructor
public class NoticeExternalServiceImpl implements NoticeExternalService {
    private final MailConfigurationService configurations;
    private final MailService mail;
    private final MessageService messages;
    private final NoticeSupport support;

    @Override
    public Long sendMail(ExternalMailRequest request) {
        var caller = caller();
        var config = configurations.configByCode(request.configCode());
        configurations.checkConfigGrant(config.getId(), caller.credentialId());
        require(request.recipients() != null && !request.recipients().isEmpty()
                        && request.recipients().stream().allMatch(receiver -> receiver != null && receiver.userId() == null),
                NoticeMessageCode.INVALID, "recipients");

        boolean useTemplate = request.templateCode() != null && !request.templateCode().isBlank();
        if (useTemplate) {
            require(request.subject() == null && request.content() == null && request.contentType() == null,
                    NoticeMessageCode.INVALID, "templateCode");
        }
        Long templateId = useTemplate ? configurations.templateByCode(request.templateCode()).getId() : null;
        MailSaveRequest task = new MailSaveRequest(
                null, null, config.getId(), templateId, request.subject(),
                useTemplate ? null : contentType(request.contentType()), request.content(),
                null, request.params(), request.recipients(), null, request.businessType(), request.businessId(),
                scopedRequestId(caller, request.requestId()), request.scheduledTime());
        return submit(() -> mail.submit(task));
    }

    @Override
    public Long publishMessage(ExternalMessageRequest request, boolean all) {
        var caller = caller();
        var target = request.target();
        require(target != null && target.all() == all, NoticeMessageCode.INVALID, "target.all");
        String category = request.messageType();
        if (all) {
            require(category == null || MessageType.ANNOUNCEMENT.name().equals(category),
                    NoticeMessageCode.INVALID, "messageType");
            category = MessageType.ANNOUNCEMENT.name();
        } else if (category == null) {
            category = MessageType.BUSINESS.name();
        }
        MessageSaveRequest task = new MessageSaveRequest(
                null, null, request.title(), request.content(), contentType(request.contentType()), category,
                target, request.actionUrl(), request.businessType(), request.businessId(),
                scopedRequestId(caller, request.requestId()), request.scheduledTime());
        return submit(() -> messages.send(task));
    }

    private ApiCallerContext.Caller caller() {
        var caller = ApiCallerContext.current();
        require(caller != null && caller.credentialId() != null && tenant().equals(caller.tenantId()),
                NoticeMessageCode.API_CALLER_REQUIRED);
        return caller;
    }

    /** 外部幂等号按凭证隔离，复用现有任务表的唯一索引和内容指纹。 */
    private String scopedRequestId(ApiCallerContext.Caller caller, String requestId) {
        return "api:" + support.fingerprint(List.of(caller.credentialId(), text(requestId, 128, "requestId")));
    }

    private String contentType(String contentType) {
        return contentType == null ? ContentType.TEXT.name() : contentType;
    }

    /** 并发首次提交由唯一索引裁决，失败事务结束后再读取并核对胜出的任务。 */
    private Long submit(Supplier<Long> action) {
        try {
            return action.get();
        } catch (DuplicateKeyException ignored) {
            return action.get();
        }
    }
}
