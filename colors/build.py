"""Write the VS Code, Terminal, iTerm and Ghostty themes from palettes.py, and check that every one can be read.

    python colors/build.py
"""
import io, json, plistlib, sys, zipfile
from pathlib import Path
from palettes import ALL, contrast, mix, rgb

ROOT = Path(__file__).parent.parent
sys.path.insert(0, str(ROOT / 'live'))
from build import scenes   # live/build.py
ANSI = 'Black Red Green Yellow Blue Magenta Cyan White'.split()

def vscode(c):
    a = lambda k, o: (c[k] if k in c else k) + '%02x' % round(o * 255)
    g = {   # each color, then everything it is used for
        'fg': 'foreground editor.foreground sideBarSectionHeader.foreground titleBar.activeForeground tab.activeForeground tab.hoverForeground tab.unfocusedActiveForeground panelTitle.activeForeground list.activeSelectionForeground list.inactiveSelectionForeground list.hoverForeground list.focusForeground menu.foreground menu.selectionForeground menubar.selectionForeground commandCenter.activeForeground dropdown.foreground input.foreground checkbox.foreground editorWidget.foreground editorSuggestWidget.foreground editorSuggestWidget.selectedForeground editorSuggestWidget.selectedIconForeground editorHoverWidget.foreground quickInput.foreground quickInputList.focusForeground quickInputList.focusIconForeground notifications.foreground notificationCenterHeader.foreground breadcrumb.focusForeground breadcrumb.activeSelectionForeground peekViewTitleLabel.foreground peekViewResult.fileForeground peekViewResult.selectionForeground button.secondaryForeground terminal.foreground activityBar.foreground activityBarTop.foreground statusBarItem.hoverForeground statusBarItem.prominentForeground statusBarItem.prominentHoverForeground inputOption.activeForeground inputValidation.infoForeground inputValidation.warningForeground inputValidation.errorForeground editorLineNumber.activeForeground agentsPanel.foreground agentsChatInput.foreground surface.foreground charts.foreground keybindingLabel.foreground inlineChat.foreground agentsNewSessionButton.foreground',
        'soft': 'icon.foreground sideBar.foreground descriptionForeground statusBar.foreground statusBar.noFolderForeground titleBar.inactiveForeground tab.inactiveForeground tab.unfocusedInactiveForeground panelTitle.inactiveForeground commandCenter.foreground breadcrumb.foreground peekViewTitleDescription.foreground peekViewResult.lineForeground sideBarTitle.foreground editorInlayHint.foreground',
        'faint': 'activityBar.inactiveForeground activityBarTop.inactiveForeground editorLineNumber.foreground editorCodeLens.foreground input.placeholderForeground editor.placeholder.foreground gitDecoration.ignoredResourceForeground editorGhostText.foreground agentsChatInput.placeholderForeground disabledForeground',
        'accent': 'textLink.foreground textLink.activeForeground list.highlightForeground editorSuggestWidget.highlightForeground quickInputList.focusHighlightForeground pickerGroup.foreground editorCursor.foreground terminalCursor.foreground progressBar.background activityBar.activeBorder activityBarTop.activeBorder tab.activeBorderTop panelTitle.activeBorder peekView.border editorLink.activeForeground notificationLink.foreground editorBracketMatch.border inputOption.activeBorder chat.inputWorkingBorderColor1 agentsGradient.tintColor chat.slashCommandForeground chat.avatarForeground',
        'bg': 'editor.background editorGutter.background terminal.background tab.activeBackground tab.unfocusedActiveBackground breadcrumb.background peekViewEditor.background editorStickyScroll.background terminalCursor.background editorPane.background',
        'side': 'sideBar.background panel.background activityBar.background activityBarTop.background tab.inactiveBackground tab.unfocusedInactiveBackground editorGroupHeader.tabsBackground sideBarSectionHeader.background peekViewResult.background agents.background agentsPanel.background editorWidget.background surface.background',
        'deep': 'titleBar.activeBackground titleBar.inactiveBackground statusBar.background statusBar.inactiveBackground statusBar.noFolderBackground',
        'raised': 'input.background dropdown.background dropdown.listBackground menu.background quickInput.background quickInputTitle.background editorSuggestWidget.background editorHoverWidget.background notifications.background notificationCenterHeader.background checkbox.background commandCenter.background breadcrumbPicker.background peekViewTitle.background textBlockQuote.background textCodeBlock.background editorStickyScrollHover.background chat.requestBubbleBackground agentsChatInput.background inlineChat.background agentsNewSessionButton.background',
        'line': 'editor.lineHighlightBackground list.hoverBackground tab.hoverBackground',
        'edge': 'sideBar.border panel.border activityBar.border titleBar.border statusBar.border tab.border tab.lastPinnedBorder editorGroup.border editorGroupHeader.tabsBorder sideBarSectionHeader.border panelSection.border panelSectionHeader.border input.border dropdown.border checkbox.border menu.border menu.separatorBackground widget.border editorWidget.border editorSuggestWidget.border editorHoverWidget.border notificationCenter.border notificationToast.border notifications.border commandCenter.border commandCenter.activeBorder pickerGroup.border textSeparator.foreground textBlockQuote.border editorIndentGuide.background1 editorWhitespace.foreground editorStickyScroll.border inlineChat.border agentsPanel.border agentsChatInput.border surface.border button.secondaryBorder agentsNewSessionButton.border charts.lines editorOverviewRuler.border',
        'select': 'editor.selectionBackground terminal.selectionBackground list.activeSelectionBackground list.focusBackground menu.selectionBackground quickInputList.focusBackground editorSuggestWidget.selectedBackground peekViewResult.selectionBackground statusBarItem.activeBackground commandCenter.activeBackground menubar.selectionBackground',
        'button': 'button.background activityBarBadge.background badge.background extensionButton.prominentBackground statusBarItem.remoteBackground agentsBadge.background agentsUnreadBadge.background',
        'on_button': 'button.foreground activityBarBadge.foreground badge.foreground extensionButton.prominentForeground statusBarItem.remoteForeground statusBarItem.remoteHoverForeground agentsBadge.foreground agentsUnreadBadge.foreground',
        'red': 'errorForeground editorError.foreground list.errorForeground list.invalidItemForeground gitDecoration.deletedResourceForeground gitDecoration.stageDeletedResourceForeground editorGutter.deletedBackground notificationsErrorIcon.foreground problemsErrorIcon.foreground inputValidation.errorBorder editorOverviewRuler.errorForeground editorOverviewRuler.deletedForeground charts.red testing.iconFailed',
        'amber': 'editorWarning.foreground list.warningForeground gitDecoration.modifiedResourceForeground gitDecoration.stageModifiedResourceForeground notificationsWarningIcon.foreground problemsWarningIcon.foreground inputValidation.warningBorder editorOverviewRuler.warningForeground charts.yellow',
        'green': 'gitDecoration.addedResourceForeground gitDecoration.untrackedResourceForeground editorGutter.addedBackground editorOverviewRuler.addedForeground charts.green testing.iconPassed',
        'blue': 'editorInfo.foreground editorGutter.modifiedBackground notificationsInfoIcon.foreground problemsInfoIcon.foreground inputValidation.infoBorder editorOverviewRuler.modifiedForeground charts.blue',
        'violet': 'gitDecoration.conflictingResourceForeground gitDecoration.submoduleResourceForeground charts.purple',
        'number': 'charts.orange',
    }
    ui = {k: c[n] for n, ks in g.items() for k in ks.split()}
    ui.update({'focusBorder': a('accent', .7), 'list.focusOutline': a('accent', .5), 'list.inactiveSelectionBackground': a('select', .6), 'list.dropBackground': a('accent', .2), 'editor.inactiveSelectionBackground': a('select', .55),
        'editor.selectionHighlightBackground': a('accent', .14), 'editor.wordHighlightBackground': a('accent', .13), 'editor.wordHighlightStrongBackground': a('special', .2), 'editor.findMatchBackground': a('amber', .34), 'editor.findMatchHighlightBackground': a('amber', .17),
        'editor.findRangeHighlightBackground': a('accent', .08), 'editor.hoverHighlightBackground': a('accent', .1), 'editor.rangeHighlightBackground': a('accent', .08), 'editorBracketMatch.background': a('accent', .14), 'editorIndentGuide.activeBackground1': a('accent', .55),
        'peekViewEditor.matchHighlightBackground': a('amber', .22), 'peekViewResult.matchHighlightBackground': a('amber', .22), 'diffEditor.insertedTextBackground': a('green', .16), 'diffEditor.removedTextBackground': a('red', .16), 'diffEditor.insertedLineBackground': a('green', .08), 'diffEditor.removedLineBackground': a('red', .08),
        'editorOverviewRuler.findMatchForeground': a('amber', .7), 'editorInlayHint.background': a('accent', .08), 'button.hoverBackground': mix(c['button'], c['fg'], .14), 'button.secondaryBackground': a('accent', .14), 'button.secondaryHoverBackground': a('accent', .22),
        'extensionButton.prominentHoverBackground': mix(c['button'], c['fg'], .14), 'statusBarItem.remoteHoverBackground': mix(c['button'], c['fg'], .14), 'statusBarItem.hoverBackground': a('accent', .16), 'statusBarItem.prominentBackground': a('accent', .16), 'statusBarItem.prominentHoverBackground': a('accent', .24), 'toolbar.hoverBackground': a('accent', .15), 'toolbar.activeBackground': a('accent', .24),
        'statusBar.debuggingBackground': c['button'], 'statusBar.debuggingForeground': c['on_button'], 'inputOption.activeBackground': a('accent', .2), 'inputValidation.infoBackground': mix(c['raised'], c['blue'], .12), 'inputValidation.warningBackground': mix(c['raised'], c['amber'], .12), 'inputValidation.errorBackground': mix(c['raised'], c['red'], .12),
        'scrollbarSlider.background': a('faint', .26), 'scrollbarSlider.hoverBackground': a('faint', .42), 'scrollbarSlider.activeBackground': a('faint', .58), 'minimapSlider.background': a('faint', .16), 'minimapSlider.hoverBackground': a('faint', .26), 'minimapSlider.activeBackground': a('faint', .36),
        'widget.shadow': '#00000059' if c['dark'] else a('fg', .14), 'scrollbar.shadow': '#00000040' if c['dark'] else a('fg', .08), 'tab.activeBorder': '#00000000', 'activityErrorBadge.background': c['red'], 'activityErrorBadge.foreground': c['bg'], 'activityWarningBadge.background': c['amber'], 'activityWarningBadge.foreground': c['bg'],
        'chat.requestBubbleHoverBackground': mix(c['raised'], c['accent'], .08), 'agentsNewSessionButton.hoverBackground': a('accent', .16), 'agentsChatInput.focusBorder': a('accent', .7), 'editorCommentsWidget.rangeBackground': a('accent', .1), 'editorCommentsWidget.rangeActiveBackground': a('accent', .18)})
    ui.update({f'terminal.ansi{b}{n}': c['ansi'][i + (8 if b else 0)] for b in ('', 'Bright') for i, n in enumerate(ANSI)})
    for i, k in enumerate(('accent', 'func', 'string', 'special', 'type', 'number')): ui[f'editorBracketHighlight.foreground{i + 1}'] = c[k]
    t = lambda scope, k, style=None: {'scope': scope.split(', '), 'settings': {'foreground': c[k], **({'fontStyle': style} if style is not None else {})}}
    tokens = [
        t('comment, punctuation.definition.comment, string.comment', 'faint', 'italic'),
        t('keyword, storage, storage.type, storage.modifier, keyword.control, keyword.operator.new, keyword.operator.expression, keyword.operator.logical.python', 'keyword'),
        t('keyword.operator, punctuation, meta.brace, meta.delimiter, punctuation.separator, punctuation.terminator', 'soft'),
        t('string, string.quoted, string.template, punctuation.definition.string, markup.inline.raw, markup.fenced_code.block, markup.raw.block', 'string'),
        t('constant.character.escape, string.regexp, constant.other.placeholder, punctuation.definition.template-expression, punctuation.section.embedded', 'special'),
        t('constant.numeric, constant.language, constant.character, support.constant, keyword.other.unit, constant.other.color', 'number'),
        t('entity.name.function, support.function, meta.function-call.generic, entity.name.command, variable.function', 'func'),
        t('entity.name.type, entity.name.class, entity.name.namespace, support.type, support.class, entity.other.inherited-class, storage.type.java, storage.type.cs, entity.name.scope-resolution', 'type'),
        t('variable, variable.other, meta.definition.variable, source.css variable', 'fg'),
        t('variable.other.property, variable.other.object.property, support.type.property-name, meta.object-literal.key, entity.other.attribute-name, variable.other.constant.property', 'type'),
        t('variable.language, variable.parameter.function.language.special.self, support.type.property-name.json, entity.name.tag.yaml', 'keyword'),
        t('variable.parameter', 'fg', 'italic'), t('variable.other.constant, variable.other.enummember', 'number'),
        t('entity.name.tag, entity.name.tag.css, entity.other.attribute-name.class.css, entity.other.attribute-name.id.css', 'keyword'),
        t('punctuation.definition.tag', 'faint'), t('entity.name.function.decorator, meta.decorator, punctuation.decorator, meta.attribute', 'special'),
        t('markup.heading, entity.name.section, markup.heading punctuation.definition.heading', 'func', 'bold'), t('markup.bold', 'fg', 'bold'), t('markup.italic', 'fg', 'italic'),
        t('markup.quote, punctuation.definition.quote.begin.markdown', 'soft', 'italic'), t('markup.underline.link, string.other.link, constant.other.reference.link', 'accent'), t('punctuation.definition.list.begin.markdown', 'keyword'),
        t('markup.inserted', 'green'), t('markup.deleted', 'red'), t('markup.changed', 'amber'), t('invalid, invalid.illegal', 'red'),
    ]
    sem = {'variable': 'fg', 'parameter': {'foreground': c['fg'], 'italic': True}, 'property': 'type', 'variable.readonly': 'number', 'property.readonly': 'type', 'enumMember': 'number', 'function': 'func', 'method': 'func', 'class': 'type', 'interface': 'type', 'enum': 'type', 'type': 'type', 'typeParameter': 'type', 'struct': 'type', 'namespace': 'type', 'keyword': 'keyword', 'decorator': 'special', 'macro': 'special', 'regexp': 'special', 'string': 'string', 'number': 'number', 'comment': 'faint'}
    return {'$schema': 'vscode://schemas/color-theme', 'name': c['name'], 'type': 'dark' if c['dark'] else 'light', 'semanticHighlighting': True, 'semanticTokenColors': {k: c[v] if isinstance(v, str) else v for k, v in sem.items()}, 'colors': dict(sorted(ui.items())), 'tokenColors': tokens}

def check(c):
    """Lowest contrast of anything written, on every surface it is written on."""
    low = 99
    for k in 'fg soft faint accent keyword func string type number special red green amber blue violet teal'.split():
        for p in 'bg line side deep raised'.split() + (['select'] if k != 'faint' else []):
            v = contrast(c[k], c[p]); low = min(low, v); assert v >= 4.45, (c['name'], k, p, round(v, 2))
    assert contrast(c['button'], c['on_button']) >= 4.5, c['name']
    for i, h in enumerate(c['ansi']):
        if not (c['dark'] and i == 0): assert contrast(h, c['bg']) >= 4.45, (c['name'], 'ansi', i)
    return low

def nscolor(h):
    """A color as macOS archives it. Without the named space (7 is sRGB) it is read as Generic RGB, which looks washed out."""
    U = plistlib.UID; kind = lambda n: {'$classname': n, '$classes': [n, 'NSObject']}; c = ' '.join(f'{v:.6f}' for v in rgb(h)).encode()
    return plistlib.dumps({'$version': 100000, '$archiver': 'NSKeyedArchiver', '$top': {'root': U(1)}, '$objects': ['$null', {'$class': U(2), 'NSColorSpace': 1, 'NSRGB': c + b'\0', 'NSComponents': c + b' 1', 'NSCustomColorSpace': U(3)}, kind('NSColor'), {'$class': U(4), 'NSID': 7}, kind('NSColorSpace')]}, fmt=plistlib.FMT_BINARY)
def terminal(c):
    d = {'name': c['name'], 'type': 'Window Settings', 'ProfileCurrentVersion': 2.07, 'BackgroundColor': nscolor(c['bg']), 'TextColor': nscolor(c['fg']), 'TextBoldColor': nscolor(c['fg']), 'CursorColor': nscolor(c['accent']), 'SelectionColor': nscolor(c['select'])}
    for i, n in enumerate(ANSI): d[f'ANSI{n}Color'] = nscolor(c['ansi'][i]); d[f'ANSIBright{n}Color'] = nscolor(c['ansi'][i + 8])
    return plistlib.dumps(d)
def iterm(c):
    q = lambda h: dict(zip(('Red Component', 'Green Component', 'Blue Component'), rgb(h)), **{'Alpha Component': 1.0, 'Color Space': 'sRGB'})
    d = {f'Ansi {i} Color': q(h) for i, h in enumerate(c['ansi'])}
    d.update({'Background Color': q(c['bg']), 'Foreground Color': q(c['fg']), 'Bold Color': q(c['fg']), 'Cursor Color': q(c['accent']), 'Cursor Text Color': q(c['bg']), 'Selection Color': q(c['select']), 'Selected Text Color': q(c['fg']), 'Link Color': q(c['accent'])})
    return plistlib.dumps(d)
def ghostty(c):
    rows = [f'palette = {i}={h}' for i, h in enumerate(c['ansi'])] + [f'{k} = {c[v]}' for k, v in (('background', 'bg'), ('foreground', 'fg'), ('cursor-color', 'accent'), ('cursor-text', 'bg'), ('selection-background', 'select'), ('selection-foreground', 'fg'))]
    return '\n'.join(rows) + '\n'

def painting(text):
    """The player and the pictures, once, for the view, the tab and the chat."""
    j = lambda d: json.dumps(d, ensure_ascii=False, separators=(',', ':'))
    themes = {c['name']: [i.rsplit('-', 1)[0], c['dark']] for i, c in ALL}
    for k, v in (('PLAYER', (ROOT / 'live/player.js').read_text(encoding='utf8')), ('SCENES', j(scenes())), ('THEMES', j(themes))): assert f'/*{k}*/' in text, k; text = text.replace(f'/*{k}*/', v)
    assert 'function lit(' in text and 'function play(' in text
    return text.encode()

def pack(folder, out):
    """A .vsix is a zip with two lists in front."""
    p = json.loads((folder / 'package.json').read_text(encoding='utf8')); files = [f for f in sorted(folder.rglob('*')) if f.is_file() and f.suffix != '.vsix' and f.name != '.DS_Store']
    esc = lambda s: s.replace('&', '&amp;').replace('<', '&lt;')
    man = f'''<?xml version="1.0" encoding="utf-8"?>
<PackageManifest Version="2.0.0" xmlns="http://schemas.microsoft.com/developer/vsx-schema/2011"><Metadata><Identity Language="en-US" Id="{p['name']}" Version="{p['version']}" Publisher="{p['publisher']}"/><DisplayName>{esc(p['displayName'])}</DisplayName><Description xml:space="preserve">{esc(p['description'])}</Description><Tags>theme,color-theme</Tags><Categories>{','.join(p['categories'])}</Categories><GalleryFlags>Public</GalleryFlags><Properties><Property Id="Microsoft.VisualStudio.Code.Engine" Value="{p['engines']['vscode']}"/><Property Id="Microsoft.VisualStudio.Code.ExtensionKind" Value="{','.join(p['extensionKind'])}"/></Properties></Metadata><Installation><InstallationTarget Id="Microsoft.VisualStudio.Code"/></Installation><Dependencies/><Assets><Asset Type="Microsoft.VisualStudio.Code.Manifest" Path="extension/package.json" Addressable="true"/><Asset Type="Microsoft.VisualStudio.Services.Content.Details" Path="extension/README.md" Addressable="true"/></Assets></PackageManifest>'''
    types = '<?xml version="1.0" encoding="utf-8"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">' + ''.join(f'<Default Extension="{e}" ContentType="{t}"/>' for e, t in (('json', 'application/json'), ('js', 'application/javascript'), ('md', 'text/markdown'), ('vsixmanifest', 'text/xml'), ('txt', 'text/plain'), ('jpg', 'image/jpeg'), ('png', 'image/png'))) + '</Types>'
    with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as z:
        def put(n, b): i = zipfile.ZipInfo(n, (2026, 1, 1, 0, 0, 0)); i.compress_type = zipfile.ZIP_DEFLATED; i.create_system = 3; z.writestr(i, b)   # a fixed date and system, so the same themes make the same file
        put('extension.vsixmanifest', man); put('[Content_Types].xml', types)
        for f in files: put('extension/' + (f.relative_to(folder).as_posix() if f.name != 'LICENSE' else 'LICENSE.txt'), painting(f.read_text(encoding='utf8')) if f.name == 'painting.js' else f.read_bytes())

def main():
    vs = ROOT / 'vscode'; (vs / 'themes').mkdir(parents=True, exist_ok=True); themes = []
    for d in ('terminal', 'iterm', 'ghostty'): (ROOT / 'mac' / d).mkdir(parents=True, exist_ok=True)
    for i, c in ALL:
        print(f"{c['name']:36} lowest contrast {check(c):.2f}")
        (vs / 'themes' / f'{i}-color-theme.json').write_text(json.dumps(vscode(c), indent=2, ensure_ascii=False) + '\n', encoding='utf8', newline='\n')
        themes.append({'label': c['name'], 'uiTheme': 'vs-dark' if c['dark'] else 'vs', 'path': f'./themes/{i}-color-theme.json'})
        (ROOT / 'mac/terminal' / f"{c['name'].replace(':', '')}.terminal").write_bytes(terminal(c)); (ROOT / 'mac/iterm' / f"{c['name'].replace(':', '')}.itermcolors").write_bytes(iterm(c))
        (ROOT / 'mac/ghostty' / c['name'].replace(':', '')).write_text(ghostty(c), encoding='utf8', newline='\n')
    p = {'name': 'quiet-west-themes', 'displayName': 'Quiet West & Dust & Starlight', 'description': 'Light and dark color themes from seven places in the American West, and one from a town of dark skies, with the moving paintings they come from.', 'version': '0.3.1', 'publisher': 'buschbrian', 'license': 'MIT', 'repository': {'type': 'git', 'url': 'https://github.com/buschbrian/claude-desktop-themes.git'}, 'engines': {'vscode': '^1.80.0'}, 'categories': ['Themes', 'Other'], 'keywords': ['theme', 'light', 'dark', 'landscape'],
        'main': './extension.js', 'browser': './extension.js', 'extensionKind': ['ui', 'workspace'], 'activationEvents': ['onWebviewPanel:quietWest.painting'], 'capabilities': {'untrustedWorkspaces': {'supported': True}, 'virtualWorkspaces': True},
        'contributes': {'themes': themes, 'views': {'explorer': [{'type': 'webview', 'id': 'quietWest.painting', 'name': 'Painting', 'icon': '$(paintcan)', 'visibility': 'collapsed'}]},
            'commands': [{'command': f'quietWest.{k}', 'title': v, 'category': 'Quiet West'} for k, v in (('open', 'Open the Painting'), ('hangBehindChat', 'Hang a Painting Behind the Chat...'), ('takeDown', 'Take Down the Painting Behind the Chat'))]}}
    (vs / 'package.json').write_text(json.dumps(p, indent=2, ensure_ascii=False) + '\n', encoding='utf8', newline='\n')
    (vs / 'LICENSE').write_bytes((ROOT / 'LICENSE').read_bytes())
    pack(vs, vs / 'quiet-west-themes.vsix')

if __name__ == '__main__': main()
