package io.github.yilers.notice;

import static org.junit.jupiter.api.Assertions.*;

import io.github.yilers.notice.config.NoticeProperties;
import io.github.yilers.notice.entity.NoticeMailConfig;
import io.github.yilers.notice.model.MailPreview;
import io.github.yilers.notice.model.NoticeTypes.SecurityMode;
import io.github.yilers.notice.support.MailSecretCipher;
import io.github.yilers.notice.support.SmtpMailSender;

import jakarta.mail.MessagingException;
import jakarta.mail.Session;
import jakarta.mail.internet.InternetAddress;
import jakarta.mail.internet.MimeMessage;
import jakarta.mail.internet.MimeMultipart;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;

import java.io.*;
import java.net.InetAddress;
import java.net.ServerSocket;
import java.nio.charset.StandardCharsets;
import java.util.Base64;
import java.util.Properties;
import java.util.concurrent.*;

/** 用回环 SMTP 仿真服务验证真实投递报文，不连接外部邮件服务器。 */
class SmtpMailSenderTest {
    private static final String MESSAGE_ID = "<notice-42@example.test>";
    private final NoticeProperties properties = new NoticeProperties();
    private final MailSecretCipher cipher = new MailSecretCipher(properties);
    private final SmtpMailSender sender = new SmtpMailSender(cipher, properties);

    @ParameterizedTest
    @ValueSource(booleans = {false, true})
    void sendsUtf8AndKeepsNoticeHeaders(boolean html) throws Exception {
        try (var server = openServer(); var executor = Executors.newSingleThreadExecutor()) {
            Future<byte[]> received = executor.submit(() -> smtp(server));
            String body = html ? "<p>中文正文</p>" : "中文正文";
            assertEquals(MESSAGE_ID, send(server, SecurityMode.NONE, new MailPreview("中文主题", body, html)));

            var message = new MimeMessage(
                    Session.getInstance(new Properties()),
                    new ByteArrayInputStream(received.get(5, TimeUnit.SECONDS)));
            assertEquals(MESSAGE_ID, message.getMessageID());
            assertEquals("中文主题", message.getSubject());
            var from = (InternetAddress) message.getFrom()[0];
            assertEquals("sender@example.test", from.getAddress());
            assertEquals("发件人", from.getPersonal());
            assertEquals("reply@example.test", message.getReplyTo()[0].toString());
            assertEquals("recipient@example.test", message.getAllRecipients()[0].toString());
            if (html) {
                var parts = (MimeMultipart) message.getContent();
                assertTrue(parts.getBodyPart(0).isMimeType("text/html"));
                assertEquals(body, parts.getBodyPart(0).getContent().toString().stripTrailing());
            } else {
                assertTrue(message.isMimeType("text/plain"));
                assertEquals(body, message.getContent().toString().stripTrailing());
            }
        }
    }

    @Test
    void requiresStartTlsBeforeSendingToAnUnencryptedServer() throws Exception {
        try (var server = openServer(); var executor = Executors.newSingleThreadExecutor()) {
            Future<byte[]> received = executor.submit(() -> smtp(server));
            var exception = assertThrows(MessagingException.class,
                    () -> send(server, SecurityMode.STARTTLS, new MailPreview("主题", "正文", false)));
            assertTrue(exception.getMessage().contains("STARTTLS"));
            assertEquals(0, received.get(5, TimeUnit.SECONDS).length);
        }
    }

    private String send(ServerSocket server, SecurityMode mode, MailPreview preview) throws Exception {
        properties.setSecretKey(Base64.getEncoder().encodeToString(new byte[32]));
        properties.setSmtpTimeoutMillis(2000);
        var config = new NoticeMailConfig();
        config.setSmtpHost("127.0.0.1");
        config.setSmtpPort(server.getLocalPort());
        config.setUsername("local-test");
        config.setPasswordCipher(cipher.encrypt("local-test-password"));
        config.setSecurityMode(mode.name());
        return sender.send(
                config, "sender@example.test", "发件人", "reply@example.test",
                "recipient@example.test", preview, MESSAGE_ID);
    }

    private static ServerSocket openServer() throws IOException {
        var server = new ServerSocket(0, 1, InetAddress.getByName("127.0.0.1"));
        server.setSoTimeout(15000);
        return server;
    }

    /** 只实现测试所需的 SMTP 命令，并保留 DATA 报文用于 MIME 校验。 */
    private static byte[] smtp(ServerSocket server) throws IOException {
        try (var socket = server.accept();
                var input = new BufferedReader(new InputStreamReader(socket.getInputStream(), StandardCharsets.ISO_8859_1));
                var output = new BufferedWriter(new OutputStreamWriter(socket.getOutputStream(), StandardCharsets.US_ASCII))) {
            socket.setSoTimeout(4000);
            var message = new ByteArrayOutputStream();
            reply(output, "220 local-test SMTP");
            for (String line; (line = input.readLine()) != null; ) {
                if (line.startsWith("EHLO")) reply(output, "250-local-test\r\n250 AUTH PLAIN");
                else if (line.startsWith("AUTH PLAIN")) reply(output, "235 authenticated");
                else if (line.equals("DATA")) {
                    reply(output, "354 end with a dot");
                    while ((line = input.readLine()) != null && !line.equals(".")) {
                        message.writeBytes((line + "\r\n").getBytes(StandardCharsets.ISO_8859_1));
                    }
                    reply(output, "250 accepted");
                } else if (line.equals("QUIT")) {
                    reply(output, "221 closing");
                    break;
                } else reply(output, "250 OK");
            }
            return message.toByteArray();
        }
    }

    private static void reply(BufferedWriter output, String line) throws IOException {
        output.write(line);
        output.write("\r\n");
        output.flush();
    }
}
