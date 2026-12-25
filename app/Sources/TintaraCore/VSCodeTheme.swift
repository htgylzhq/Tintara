import Foundation

/// 借用内置的 Light Modern 和 Dark Modern，在用户设置里按主题分组覆盖颜色，不需要安装扩展。
enum VSCodeTheme {
    static let light = "Light Modern"
    static let dark = "Dark Modern"

    static func colors(for group: ThemeGroup) throws -> String { try scoped(group, workbench) }
    static func tokens(for group: ThemeGroup) throws -> String { try scoped(group) { ["textMateRules": rules($0)] } }
    static func semantic(for group: ThemeGroup) throws -> String {
        try scoped(group) {
            ["rules": ["newOperator": $0.hues.purple, "stringLiteral": $0.hues.green, "customLiteral": $0.hues.blue, "numberLiteral": $0.hues.yellow]]
        }
    }

    /// 每个主题占一行，用户的设置文件仍便于浏览。
    private static func scoped(_ group: ThemeGroup, _ make: (Palette) -> [String: Any]) throws -> String {
        let lines = try [(light, group.light), (dark, group.dark)].map { name, palette in
            let data = try JSONSerialization.data(withJSONObject: make(palette), options: [.sortedKeys, .withoutEscapingSlashes])
            return "    \"[\(name)]\": " + String(decoding: data, as: UTF8.self)
        }
        return "{\n" + lines.joined(separator: ",\n") + "\n  }"
    }

    static func workbench(_ palette: Palette) -> [String: Any] {
        let surface = palette.surface, ink = palette.ink, accent = palette.accent, hues = palette.hues
        let chrome = ZedTheme.chrome(palette), muted = ZedTheme.muted(palette)
        func mix(_ share: Double) -> String { ZedTheme.mix(surface, ink, share) }
        let faint = mix(0.55), raised = mix(0.07), border = mix(0.18)
        let clear = "#00000000"
        let roles: [(String, String)] = [
            (chrome, """
            activityBar.background sideBar.background sideBarSectionHeader.background statusBar.background statusBar.noFolderBackground
            statusBar.inactiveBackground titleBar.activeBackground titleBar.inactiveBackground panel.background editorGroupHeader.tabsBackground
            editorGroupHeader.connectedTabsBackground tab.inactiveBackground notificationCenterHeader.background peekViewResult.background
            peekViewEditorGutter.background diffEditor.unchangedRegionBackground
            """),
            (surface, """
            editor.background editorGutter.background terminal.background tab.activeBackground tab.selectedBackground breadcrumb.background
            editorWidget.background editorSuggestWidget.background editorHoverWidget.background quickInput.background menu.background
            notifications.background dropdown.background dropdown.listBackground input.background checkbox.background debugToolBar.background
            settings.dropdownBackground peekViewEditor.background editorStickyScroll.background button.foreground badge.foreground
            activityBarBadge.foreground statusBarItem.remoteForeground statusBar.debuggingForeground
            """),
            (raised, """
            button.secondaryBackground textBlockQuote.background textCodeBlock.background textPreformat.background keybindingLabel.background
            welcomePage.tileBackground tab.hoverBackground tab.unfocusedHoverBackground
            """),
            (mix(0.05), "editor.lineHighlightBackground"),
            (mix(0.12), "button.secondaryHoverBackground statusBarItem.prominentBackground"),
            (border, """
            activityBar.border sideBar.border sideBarSectionHeader.border statusBar.border titleBar.border panel.border panelInput.border
            editorGroup.border editorGroupHeader.tabsBorder tab.border tab.lastPinnedBorder editorOverviewRuler.border widget.border
            editorWidget.border menu.border menu.separatorBackground notifications.border dropdown.border input.border checkbox.border button.border
            settings.dropdownBorder settings.numberInputBorder settings.textInputBorder searchEditor.textInputBorder pickerGroup.border
            textBlockQuote.border textSeparator.foreground notebook.cellBorderColor surface.border browser.border agentsPanel.border
            agentsChatInput.border agentsNewSessionButton.border modernActivityBar.border editorIndentGuide.background1 editorRuler.foreground
            """),
            (ink, """
            foreground editor.foreground sideBar.foreground sideBarTitle.foreground sideBarSectionHeader.foreground activityBar.foreground
            titleBar.activeForeground tab.activeForeground tab.selectedForeground panelTitle.activeForeground terminal.foreground
            editorLineNumber.activeForeground menu.foreground menu.selectionForeground quickInput.foreground quickInputList.focusForeground
            quickInputList.focusIconForeground list.activeSelectionForeground list.activeSelectionIconForeground dropdown.foreground
            input.foreground inputOption.activeForeground notifications.foreground notificationCenterHeader.foreground
            settings.headerForeground button.secondaryForeground keybindingLabel.foreground textPreformat.foreground editorWidget.foreground
            modernActivityBarItem.activeForeground modernActivityBarItem.hoverForeground statusBarItem.hoverForeground breadcrumb.focusForeground
            """),
            (muted, """
            descriptionForeground icon.foreground statusBar.foreground titleBar.inactiveForeground tab.inactiveForeground
            panelTitle.inactiveForeground activityBar.inactiveForeground breadcrumb.foreground
            """),
            (faint, "editorLineNumber.foreground input.placeholderForeground editorIndentGuide.activeBackground1"),
            (accent, """
            focusBorder button.background badge.background activityBarBadge.background activityBar.activeBorder progressBar.background
            tab.activeBorderTop tab.selectedBorderTop panelTitle.activeBorder terminal.tab.activeBorder terminalCursor.foreground
            editorCursor.foreground textLink.foreground textLink.activeForeground pickerGroup.foreground inputOption.activeBorder
            settings.modifiedItemIndicator statusBar.focusBorder statusBarItem.focusBorder statusBarItem.remoteBackground
            statusBar.debuggingBackground quickInputList.focusHighlightForeground list.highlightForeground list.focusAndSelectionOutline
            agentsChatInput.focusBorder welcomePage.progress.foreground chat.slashCommandForeground
            """),
            (ZedTheme.mix(accent, ink, 0.2), "button.hoverBackground"),
            (accent + "3D", "editor.selectionBackground terminal.selectionBackground inputOption.activeBackground chat.slashCommandBackground"),
            (accent + "24", """
            editor.inactiveSelectionBackground editor.selectionHighlightBackground terminal.inactiveSelectionBackground list.dropBackground
            notebook.selectedCellBackground
            """),
            (ink + "1F", """
            list.activeSelectionBackground list.inactiveSelectionBackground list.focusBackground quickInputList.focusBackground
            menu.selectionBackground actionBar.toggledBackground modernActivityBarItem.activeBackground statusBarItem.compactHoverBackground
            """),
            (ink + "12", "list.hoverBackground statusBarItem.hoverBackground modernActivityBarItem.hoverBackground toolbar.hoverBackground"),
            (hues.yellow + "66", "editor.findMatchBackground"),
            (hues.yellow + "33", "editor.findMatchHighlightBackground peekViewEditor.matchHighlightBackground peekViewResult.matchHighlightBackground"),
            (clear, "tab.activeBorder tab.unfocusedActiveBorder"),
            (border, "tab.unfocusedActiveBorderTop"),
            (hues.cyan, "editorBracketHighlight.foreground3"),
            (hues.red, """
            errorForeground editorError.foreground editorGutter.deletedBackground statusBarItem.errorBackground
            gitDecoration.deletedResourceForeground gitDecoration.stageDeletedResourceForeground list.errorForeground
            """),
            (hues.green, """
            editorGutter.addedBackground ports.iconRunningProcessForeground gitDecoration.addedResourceForeground
            gitDecoration.untrackedResourceForeground
            """),
            (hues.yellow, """
            editorWarning.foreground editorGutter.modifiedBackground gitDecoration.modifiedResourceForeground
            gitDecoration.stageModifiedResourceForeground chat.editedFileForeground list.warningForeground
            """),
            (hues.blue, "editorInfo.foreground editorBracketHighlight.foreground1 gitDecoration.renamedResourceForeground"),
            (hues.purple, "editorBracketHighlight.foreground2 gitDecoration.conflictingResourceForeground"),
            (faint, "gitDecoration.ignoredResourceForeground"),
        ]
        var result: [String: Any] = [:]
        for (color, names) in roles { for name in names.split(whereSeparator: \.isWhitespace) { result[String(name)] = color } }
        let ansi = [
            ("Black", ink), ("Red", hues.red), ("Green", hues.green), ("Yellow", hues.yellow),
            ("Blue", hues.blue), ("Magenta", hues.purple), ("Cyan", hues.cyan), ("White", muted),
        ]
        for (name, color) in ansi {
            result["terminal.ansi\(name)"] = color
            result["terminal.ansiBright\(name)"] = color
        }
        return result
    }

    /// 同样具体的规则里后写的优先，所以这里要列出内置主题用到的全部范围。
    private static func rules(_ palette: Palette) -> [[String: Any]] {
        let hues = palette.hues, ink = palette.ink, muted = ZedTheme.muted(palette)
        func rule(_ scopes: String, _ color: String, _ style: String? = nil) -> [String: Any] {
            var settings = ["foreground": color]
            settings["fontStyle"] = style
            return ["scope": scopes.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }, "settings": settings]
        }
        return [
            rule("""
            meta.embedded, source.groovy.embedded, source.coffee.embedded, string meta.image.inline.markdown, variable, support.variable,
            entity.name.variable, meta.definition.variable.name, variable.legacy.builtin.python, variable.other.constant,
            variable.other.enummember, meta.object-literal.key, meta.structure.dictionary.key.python, source.css variable,
            source.powershell variable.other.member, variable.language.wildcard.java, storage.modifier.import.java, storage.modifier.package.java,
            meta.template.expression, keyword.operator, meta.preprocessor, entity.name.label, meta.embedded.assembly, entity.name.operator
            """, ink),
            rule("punctuation, punctuation.definition.tag, punctuation.separator.namespace.ruby, support.other.parenthesis.regexp", muted),
            rule("""
            keyword, keyword.control, storage, storage.type, storage.modifier, constant.language, keyword.operator.new, keyword.operator.expression,
            keyword.operator.cast, keyword.operator.sizeof, keyword.operator.alignof, keyword.operator.typeid, keyword.operator.alignas,
            keyword.operator.instanceof, keyword.operator.logical.python, keyword.operator.wordlike, keyword.operator.noexcept,
            keyword.operator.delete, source.cpp keyword.operator.new, source.cpp keyword.operator.delete, keyword.other.using,
            keyword.other.directive.using, keyword.other.operator, punctuation.definition.template-expression.begin,
            punctuation.definition.template-expression.end, punctuation.section.embedded, punctuation.section.embedded.begin.php,
            punctuation.section.embedded.end.php, entity.name.function.preprocessor, storage.type.cs, storage.type.modifier.cs, storage.type.variable.cs
            """, hues.purple),
            rule("""
            string, string.value, string.tag, string.regexp, meta.preprocessor.string, markup.inline.raw, constant.character.escape,
            string.comment.buffered.block.pug, string.quoted.pug, string.interpolated.pug, string.unquoted.plain.in.yaml,
            string.unquoted.plain.out.yaml, string.unquoted.block.yaml, string.quoted.single.yaml, string.quoted.double.xml,
            string.quoted.single.xml, string.unquoted.cdata.xml, string.quoted.double.html, string.quoted.single.html, string.unquoted.html,
            string.quoted.double.handlebars, string.quoted.single.handlebars, support.constant.property-value, support.constant.font-name,
            support.constant.media-type, support.constant.media, support.constant.color, constant.other.color.rgb-value, constant.other.rgb-value,
            constant.character.character-class.regexp, constant.character.set.regexp, constant.other.character-class.regexp,
            constant.other.character-class.set.regexp, punctuation.definition.group.regexp, punctuation.definition.group.assertion.regexp,
            punctuation.definition.character-class.regexp, punctuation.character.set.begin.regexp, punctuation.character.set.end.regexp
            """, hues.green),
            rule("""
            constant, constant.numeric, constant.character, constant.regexp, constant.other.option, constant.other.placeholder,
            constant.sha.git-rebase, keyword.other.unit, keyword.operator.plus.exponent, keyword.operator.minus.exponent, meta.preprocessor.numeric,
            support.constant.math, support.constant.dom, support.constant.json, entity.other.attribute, entity.other.attribute-name,
            entity.other.attribute-name.scss, keyword.operator.quantifier.regexp, keyword.operator.or.regexp, keyword.operator.negation.regexp,
            keyword.control.anchor.regexp
            """, hues.yellow),
            rule("""
            entity.name.function, support.function, support.constant.handlebars, support.function.git-rebase,
            entity.name.operator.custom-literal
            """, hues.blue),
            rule("""
            entity.name.type, entity.name.class, entity.name.namespace, entity.name.scope-resolution, entity.other.inherited-class, support.class,
            support.type, support.type.property-name, support.type.vendored.property-name, support.type.property-name.json,
            meta.type.cast.expr, meta.type.new.expr, storage.type.annotation.groovy, storage.type.annotation.java, storage.type.boolean.go,
            storage.type.byte.go, storage.type.error.go, storage.type.numeric.go, storage.type.rune.go, storage.type.string.go,
            storage.type.uintptr.go, storage.type.generic.cs, storage.type.generic.groovy, storage.type.generic.java, storage.type.groovy,
            storage.type.java, storage.type.token.java, storage.type.object.array.groovy, storage.type.object.array.java,
            storage.type.parameters.groovy, storage.type.primitive.groovy, storage.type.primitive.java, storage.type.primitive.array.groovy,
            storage.type.primitive.array.java
            """, hues.cyan),
            rule("""
            entity.name.tag, entity.name.tag.css, entity.name.tag.less, entity.name.selector, entity.other.attribute-name.class.css,
            entity.other.attribute-name.id.css, entity.other.attribute-name.parent-selector.css, entity.other.attribute-name.parent.less,
            entity.other.attribute-name.pseudo-element.css, source.css entity.other.attribute-name.class,
            source.css entity.other.attribute-name.pseudo-class, source.css.less entity.other.attribute-name.id, variable.language, invalid,
            markup.deleted
            """, hues.red),
            rule("markup.inserted", hues.green),
            rule("markup.changed", hues.yellow),
            rule("meta.diff.header, header", hues.blue),
            rule("markup.heading", hues.blue, "bold"),
            rule("markup.bold, strong", ink, "bold"),
            rule("markup.italic, emphasis", ink, "italic"),
            rule("markup.underline", ink, "underline"),
            rule("punctuation.definition.quote.begin.markdown, punctuation.definition.list.begin.markdown", palette.accent),
            rule("comment, punctuation.definition.comment", muted, "italic"),
        ]
    }
}
