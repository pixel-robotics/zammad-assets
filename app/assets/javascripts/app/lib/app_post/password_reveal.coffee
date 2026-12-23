class App.PasswordReveal
  @init: ->
    @attach(document.body)
    new MutationObserver((mutations) =>
      for mutation in mutations
        for node in mutation.addedNodes when node.nodeType is Node.ELEMENT_NODE
          @attach(node)
    ).observe(document.body, childList: true, subtree: true)

    $(document).on('mousedown', '.js-passwordReveal', (e) -> e.preventDefault())
    $(document).on('click', '.js-passwordReveal', (e) =>
      e.preventDefault()
      button = $(e.currentTarget)
      @toggle(button, button.siblings('input').attr('type') is 'password')
    )

    # the browser stores the password only if the field is a password field again when the form is sent
    document.addEventListener('submit', (e) =>
      $(e.target).find('.js-passwordReveal').each((i, button) => @toggle($(button), false))
    , true)

  @attach: (root) ->
    $(root).find('input[type=password]').addBack('input[type=password]').each((i, input) =>
      return if input.parentNode?.classList.contains('password-reveal')
      $(input)
        .wrap('<span class="password-reveal"></span>')
        .after($('<button type="button" class="password-reveal-button js-passwordReveal"></button>').html(App.Utils.icon('eye')))
      @toggle($(input).siblings('.js-passwordReveal'), false)
    )

  @toggle: (button, visible) ->
    button.siblings('input').attr('type', if visible then 'text' else 'password')
    label = App.i18n.translatePlain(if visible then 'Hide' else 'Show')
    button
      .toggleClass('is-active', visible)
      .attr('title', label)
      .attr('aria-label', label)
      .attr('aria-pressed', visible)

$(-> App.PasswordReveal.init())
