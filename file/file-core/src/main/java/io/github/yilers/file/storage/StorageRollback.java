package io.github.yilers.file.storage;

import lombok.extern.slf4j.Slf4j;

import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

/** 仅补偿本次事务新分配的资源。已合并的分片对象保留给重试，禁止回滚时删除共享文件。 */
@Slf4j
public final class StorageRollback {
    private StorageRollback() {}

    public static void register(Runnable cleanup) {
        if (!TransactionSynchronizationManager.isSynchronizationActive()) return;
        TransactionSynchronizationManager.registerSynchronization(
                new TransactionSynchronization() {
                    @Override
                    public void afterCompletion(int status) {
                        if (status != STATUS_ROLLED_BACK) return;
                        try {
                            cleanup.run();
                        } catch (RuntimeException e) {
                            log.warn("文件事务回滚补偿失败，需核查存储端。异常类型 {}", e.getClass().getName());
                        }
                    }
                });
    }
}
