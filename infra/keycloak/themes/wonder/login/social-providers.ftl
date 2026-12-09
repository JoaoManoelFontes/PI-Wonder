<#macro show social>
  <div class="wonder-social-divider">
    <span>${msg("identity-provider-login-label")}</span>
  </div>

  <div id="kc-social-providers">
    <ul class="wonder-social-list">
      <#list social.providers as p>
        <li>
          <a id="social-${p.alias}" class="wonder-social-button" href="${p.loginUrl}" aria-label="${msg('continueWithProvider', p.displayName)}">
            <#if p.alias == "google">
              <img src="${url.resourcesPath}/img/google-icon.svg" alt="" aria-hidden="true">
            <#elseif p.iconClasses?has_content>
              <span class="wonder-social-provider-icon ${p.iconClasses}" aria-hidden="true"></span>
            </#if>
            <span>${msg("continueWithProvider", p.displayName)}</span>
          </a>
        </li>
      </#list>
    </ul>
  </div>
</#macro>
