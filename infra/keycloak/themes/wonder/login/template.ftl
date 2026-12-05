<#import "field.ftl" as field>
<#macro username>
  <#assign label><#if !realm.loginWithEmailAllowed>${msg("username")}<#elseif !realm.registrationEmailAsUsername>${msg("usernameOrEmail")}<#else>${msg("email")}</#if></#assign>
  <@field.group name="username" label=label>
    <div class="${properties.kcInputGroup}">
      <div class="${properties.kcInputGroupItemClass} ${properties.kcFill}">
        <span class="${properties.kcInputClass} ${properties.kcFormReadOnlyClass}"><input id="kc-attempted-username" value="${auth.attemptedUsername}" readonly></span>
      </div>
      <div class="${properties.kcInputGroupItemClass}">
        <button id="reset-login" class="${properties.kcFormPasswordVisibilityButtonClass}" type="button" aria-label="${msg('restartLoginTooltip')}" onclick="location.href='${url.loginRestartFlowUrl}'"><span aria-hidden="true">↻</span></button>
      </div>
    </div>
  </@field.group>
</#macro>

<#macro registrationLayout bodyClass="" displayInfo=false displayMessage=true displayRequiredFields=false>
<!DOCTYPE html>
<html<#if realm.internationalizationEnabled> lang="${locale.currentLanguageTag}" dir="${(locale.rtl)?then('rtl','ltr')}"<#else> lang="pt-BR"</#if>>
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
  <meta name="robots" content="noindex, nofollow">
  <title>${msg("loginTitle",(realm.displayName!''))}</title>
  <#if properties.stylesCommon?has_content><#list properties.stylesCommon?split(' ') as style><link href="${url.resourcesCommonPath}/${style}" rel="stylesheet"></#list></#if>
  <#if properties.styles?has_content><#list properties.styles?split(' ') as style><link href="${url.resourcesPath}/${style}" rel="stylesheet"></#list></#if>
  <script type="importmap">{"imports":{"rfc4648":"${url.resourcesCommonPath}/vendor/rfc4648/rfc4648.js"}}</script>
  <script type="module" src="${url.resourcesPath}/js/passwordVisibility.js"></script>
  <script type="module">
    import { startSessionPolling } from "${url.resourcesPath}/js/authChecker.js";
    startSessionPolling("${url.ssoLoginInOtherTabsUrl?no_esc}");
  </script>
</head>
<body class="wonder-auth ${bodyClass}">
  <div class="wonder-shell">
    <section class="wonder-hero" aria-label="Wonder">
      <img class="wonder-glow wonder-glow-top" src="${url.resourcesPath}/img/glow-top.svg" alt="">
      <img class="wonder-glow wonder-glow-bottom" src="${url.resourcesPath}/img/glow-bottom.svg" alt="">
      <a class="wonder-back wonder-back-mobile" href="${url.loginRestartFlowUrl}" aria-label="Voltar"><img src="${url.resourcesPath}/img/back-icon.svg" alt=""></a>
      <img class="wonder-logo" src="${url.resourcesPath}/img/wonder-logo.svg" alt="Wonder">
      <div class="wonder-presentation">
        <p class="wonder-eyebrow">BEM-VINDO AO WONDER</p>
        <h2>Seu cuidado,<br>do seu jeito.</h2>
        <p class="wonder-copy">Encontre profissionais, escolha seus serviços e agende com praticidade.</p>
        <ul class="wonder-benefits">
          <li><span class="wonder-benefit-icon"><img src="${url.resourcesPath}/img/calendar-icon.svg" alt=""></span><strong>Agendamento simples</strong></li>
          <li><span class="wonder-benefit-icon"><img src="${url.resourcesPath}/img/bell-icon.svg" alt=""></span><strong>Acompanhe seus horários</strong></li>
          <li><span class="wonder-benefit-icon"><img src="${url.resourcesPath}/img/star-icon.svg" alt=""></span><strong>Profissionais avaliados</strong></li>
        </ul>
      </div>
    </section>

    <main class="wonder-panel">
      <a class="wonder-back wonder-back-desktop" href="${url.loginRestartFlowUrl}" aria-label="Voltar"><img src="${url.resourcesPath}/img/back-icon.svg" alt=""></a>
      <div class="wonder-content">
        <header class="wonder-heading">
          <p class="wonder-eyebrow">ACESSE SUA CONTA</p>
          <h1 id="kc-page-title"><#nested "header"></h1>
          <p class="wonder-subtitle"><#if bodyClass?contains("wonder-login-page")>Entre para acessar seus agendamentos e serviços.<#else>Continue seu acesso ao Wonder.</#if></p>
        </header>

        <#if auth?has_content && auth.showUsername() && !auth.showResetCredentials()>
          <div class="wonder-attempted"><#nested "show-username"><@username /></div>
        </#if>

        <#if displayMessage && message?has_content && (message.type != 'warning' || !isAppInitiatedAction??)>
          <div class="wonder-alert wonder-alert-${message.type}" role="alert">
            <img src="${url.resourcesPath}/img/error-icon.svg" alt="">
            <div><strong><#if message.type == 'error'>Não foi possível entrar<#elseif message.type == 'success'>Tudo certo<#else>Atenção</#if></strong><span>${kcSanitize(message.summary)?no_esc}</span></div>
          </div>
        </#if>

        <div class="wonder-form"><#nested "form"></div>

        <#if auth?has_content && auth.showTryAnotherWayLink()>
          <form id="kc-select-try-another-way-form" action="${url.loginAction}" method="post">
            <input type="hidden" name="tryAnotherWay" value="on">
            <button id="try-another-way" type="submit" class="wonder-secondary">${msg("doTryAnotherWay")}</button>
          </form>
        </#if>

        <#if displayInfo><div class="wonder-info"><#nested "info"></div></#if>
        <div class="wonder-social"><#nested "socialProviders"></div>
      </div>
    </main>
  </div>
</body>
</html>
</#macro>
