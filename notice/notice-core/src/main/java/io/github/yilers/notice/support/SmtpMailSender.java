package io.github.yilers.notice.support;

import io.github.yilers.notice.config.NoticeProperties;
import io.github.yilers.notice.entity.NoticeMailConfig;
import io.github.yilers.notice.model.MailPreview;
import io.github.yilers.notice.model.NoticeTypes.SecurityMode;

import jakarta.mail.Transport;
import jakarta.mail.internet.InternetAddress;
import jakarta.mail.internet.MimeMessage;

import lombok.RequiredArgsConstructor;

import org.dromara.email.jakarta.comm.config.MailSmtpConfig;
import org.dromara.email.jakarta.core.service.MailBuild;
import org.dromara.email.jakarta.core.service.MailService;
import org.springframework.stereotype.Component;

import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Properties;

/** 使用 SMS4J 组装邮件，按当次租户配置建立 SMTP 会话。 */
@Component
@RequiredArgsConstructor
public class SmtpMailSender {
    /** 读取发件配置时解密 SMTP 授权码。 */
    private final MailSecretCipher cipher;

    /** 统一设置 SMTP 连接、读取和写入超时。 */
    private final NoticeProperties properties;

    /** 只执行一次 SMTP 投递，发送失败后由通知任务记录结果和安排重试。 */
    public String send(
            NoticeMailConfig config,
            String fromAddress,
            String fromName,
            String replyTo,
            String recipient,
            MailPreview preview,
            String stableMessageId)
            throws Exception {
        String password = cipher.decrypt(config.getPasswordCipher());
        MailSmtpConfig smtp = MailSmtpConfig.builder()
                .smtpServer(config.getSmtpHost())
                .port(config.getSmtpPort().toString())
                .username(config.getUsername())
                .password(password)
                .fromAddress(fromAddress)
                .nickName(fromName)
                .isSSL(Boolean.toString(SecurityMode.TLS.name().equals(config.getSecurityMode())))
                .maxRetries(0)
                .build();

        // 直接用本次配置创建客户端，避免把租户账号放进 SMS4J 的全局配置工厂。
        MailService client = (MailService) MailBuild.build(smtp);
        MimeMessage message = (MimeMessage) client.messageBuild(
                List.of(recipient), preview.subject(), preview.html() ? null : preview.content(),
                preview.html() ? List.of(preview.content()) : null, null, null, null, null, null);
        message.setSubject(preview.subject(), StandardCharsets.UTF_8.name());
        if (!preview.html()) message.setText(preview.content(), StandardCharsets.UTF_8.name());
        if (replyTo != null && !replyTo.isBlank()) message.setReplyTo(InternetAddress.parse(replyTo));

        // SMS4J 的直接发送入口不支持设置这些会话参数，也不能保留指定的 Message-ID。
        configureSession(message.getSession().getProperties(), config.getSecurityMode());
        message.saveChanges();
        if (stableMessageId != null) message.setHeader("Message-ID", stableMessageId);
        try (Transport transport = message.getSession().getTransport("smtp")) {
            transport.connect(config.getSmtpHost(), config.getSmtpPort(), config.getUsername(), password);
            transport.sendMessage(message, message.getAllRecipients());
        }
        return message.getMessageID();
    }

    /** 为当前租户的 SMTP 会话补齐 STARTTLS、主机名校验和超时。 */
    private void configureSession(Properties options, String securityMode) {
        boolean startTls = SecurityMode.STARTTLS.name().equals(securityMode);
        options.setProperty("mail.smtp.starttls.enable", Boolean.toString(startTls));
        options.setProperty("mail.smtp.starttls.required", Boolean.toString(startTls));
        options.setProperty("mail.smtp.ssl.checkserveridentity", "true");
        String timeout = Integer.toString(properties.getSmtpTimeoutMillis());
        for (String option : List.of("connectiontimeout", "timeout", "writetimeout")) {
            options.setProperty("mail.smtp." + option, timeout);
        }
    }
}
