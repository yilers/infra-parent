package io.github.yilers.upm.orgsync;

import io.github.yilers.upm.i18n.UpmAccessMessage;
import io.github.yilers.web.exception.CommonException;
import org.springframework.stereotype.Component;

import java.util.List;
import java.util.Map;
import java.util.function.Function;
import java.util.stream.Collectors;

/**
 * 组织同步平台适配器注册表。
 */
@Component
public class OrgSyncProviderRegistry {

    private final Map<String, OrgSyncProvider> providerMap;

    public OrgSyncProviderRegistry(List<OrgSyncProvider> providers) {
        providerMap = providers.stream().collect(Collectors.toUnmodifiableMap(
                OrgSyncProvider::platform, Function.identity()));
    }

    public OrgSyncProvider get(String platform) {
        OrgSyncProvider provider = providerMap.get(platform);
        if (provider == null) {
            throw new CommonException(UpmAccessMessage.THIRD_PLATFORM_UNSUPPORTED);
        }
        return provider;
    }

    /**
     * 判断当前服务是否已实现指定平台的组织同步流程。
     *
     * @param platform 平台编码
     * @return 已注册对应同步实现时返回 true
     */
    public boolean supports(String platform) {
        return providerMap.containsKey(platform);
    }
}
