import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import org.mauikit.controls as Maui
import org.mauikit.filebrowsing as FM

import org.mauikit.archiver as Arc

Maui.InfoDialog
{
    id: control
    Binding
    {
        target: control.footer.contentItem
        property: "layoutDirection"
        value: Qt.RightToLeft
    }
    padding: 0
    spacing: Maui.Style.space.small
    Binding
    {
        target: control.contentItem
        property: "rightPadding"
        value: Maui.Style.contentMargins + control.contentItem.effectiveScrollBarWidth
    }
    Binding
    {
        target: control.footer
        property: "padding"
        value: Maui.Style.contentMargins
    }

    onOpened:
    {
        _archiveNameField.forceActiveFocus()

        if(!hasAvailableAlgorithms)
        {
            control.alert(i18n("No supported compression tools were found in PATH."), 2)
        }else
        {
            _formatBox.currentIndex = 0
            _algorithmBox.currentIndex = 0
            control.resetCompressionLevel()
            control.resetEncryption()
        }
    }

    signal done(var files, string path, string name, int type)

    /**
      *@brief The preferred location where the final archive file will be saved at
      */
    property string destination : _compressor.defaultSaveDir
    property url destinationUrl

    readonly property var compressionProfiles: _compressor.availableAlgorithms
    readonly property var formatOptions: control.buildFormatOptions(control.compressionProfiles)
    readonly property bool hasAvailableAlgorithms: formatOptions.length > 0
    readonly property var formatLabels: control.formatOptions.map(function(option) { return option.label ? option.label : "" })
    readonly property var currentFormat: (_formatBox.currentIndex >= 0 && _formatBox.currentIndex < control.formatOptions.length) ? control.formatOptions[_formatBox.currentIndex] : ({})
    readonly property var algorithmOptions: control.algorithmsForFormat(control.compressionProfiles, control.currentFormat.id ? control.currentFormat.id : "")
    readonly property var algorithmLabels: control.algorithmOptions.map(function(option) { return option.methodLabel ? option.methodLabel : "" })
    readonly property var currentAlgorithm: (_algorithmBox.currentIndex >= 0 && _algorithmBox.currentIndex < control.algorithmOptions.length) ? control.algorithmOptions[_algorithmBox.currentIndex] : ({})
    readonly property string currentExtension: currentAlgorithm.extension ? currentAlgorithm.extension : ""
    readonly property bool encryptionAvailable: currentAlgorithm.encryptionEnabled === true
    property int compressionLevel: 0
    property string archiveNameError: ""

    onDestinationChanged: destinationUrl = control.ensureDestinationUrl(destination)

    property var urls: []
    property bool showList: true

    title: i18n("Compress")
    width: parent ? Math.min(implicitWidth, parent.width - leftMargin - rightMargin) : implicitWidth
    height: parent ? Math.min(implicitHeight, parent.height - topMargin - bottomMargin) : implicitHeight
    standardButtons: Dialog.Cancel | Dialog.Apply

    Component.onCompleted:
    {
        const createButton = standardButton(Dialog.Apply)
        createButton.text = i18n("Create")
        createButton.enabled = Qt.binding(() => control.hasAvailableAlgorithms
            && _archiveNameField.text.length > 0 && control.archiveNameError.length === 0
            && (!_passwordSwitch.checked || (_passwordField.text.length > 0
                && _passwordField.text === _confirmPasswordField.text)))
    }

    onRejected: control.clear()
    onApplied:
    {
        if (!control.validateOptions() || !control.checkExistance(_archiveNameField.text, control.destinationUrl, control.currentExtension))
            return

        control.done(control.urls, control.destinationUrl.toString(), _archiveNameField.text, _formatBox.currentIndex)
    }

    Action
    {
        id: _compressSuccessAction
        text: i18n("OK")
    }

    Maui.InfoDialog
    {
        id: _progressDialog
        title: i18n("Creating archive…")
        width: parent ? Math.min(implicitWidth, parent.width - leftMargin - rightMargin) : implicitWidth

        Maui.ProgressIndicator
        {
            Layout.fillWidth: true
        }
    }

    Arc.Compressor
    {
        id: _compressor
        onCompressionFinished: (url, ok) =>
                               {
                                   _progressDialog.close()
                                   if(ok)
                                   {
                                       control.clear()
                                       control.close()
                                   }

                                   Maui.App.rootComponent.notify(ok ? "dialog-information" : FM.FM.getIconName(url),
                                                                 ok ? i18nd("mauikitarchiver", "File compressed successfully") : i18n("Failed to compress"),
                                                                 control.displayPath(url),
                                                                 ok ? [] : [_compressSuccessAction])
                               }
    }

    Maui.TextField
    {
        id: _archiveNameField
        Layout.fillWidth: true
        Maui.Controls.title: i18n("Archive name")
        Maui.Controls.status: text.length === 0 || control.archiveNameError.length > 0 ? Maui.Controls.Negative : Maui.Controls.Normal

        onTextChanged:
        {
            control.checkExistance(text, control.destinationUrl, control.currentExtension)
        }
    }

    Label
    {
        Layout.fillWidth: true
        text: _archiveNameField.text.length === 0 ? i18n("Archive name cannot be empty.")
            : control.archiveNameError.length > 0 ? control.archiveNameError : i18n("Name of the new archive, without its extension.")
        font.pointSize: Maui.Style.fontSizes.small
        opacity: 0.6
        color: _archiveNameField.Maui.Controls.status === Maui.Controls.Negative ? _archiveNameField.Maui.Theme.negativeBackgroundColor : _archiveNameField.Maui.Theme.textColor
        wrapMode: Text.NoWrap
        elide: Text.ElideRight
    }

    Maui.SectionItem
    {
        Layout.fillWidth: true
        Layout.topMargin: Maui.Style.space.medium
        flat: true
        padding: 0
        label1.text: i18n("Destination")
        label2.text:
        {
            const path = control.displayPath(control.destinationUrl)
            return _archiveNameField.text.length > 0
                ? path.replace(/\/$/, "") + "/" + _archiveNameField.text + control.currentExtension
                : path
        }
        label2.wrapMode: Text.Wrap

        template.content: Button
        {
            text: i18n("Choose")
            onClicked: control.pickDestination()
        }
    }

    Maui.SectionItem
    {
        Layout.fillWidth: true
        Layout.topMargin: Maui.Style.space.medium
        flat: true
        padding: 0
        label1.text: i18n("Archive format")
        label2.text: i18n("Choose the archive container")
        label2.wrapMode: Text.Wrap

        ComboBox
        {
            id: _formatBox
            Layout.fillWidth: true
            enabled: control.hasAvailableAlgorithms
            model: control.formatLabels
            currentIndex: control.hasAvailableAlgorithms ? 0 : -1

            onActivated:
            {
                _algorithmBox.currentIndex = 0
                control.resetCompressionLevel()
                control.resetEncryption()
                control.checkExistance(_archiveNameField.text, control.destinationUrl, control.currentExtension)
            }
        }
    }

    Maui.SectionItem
    {
        Layout.fillWidth: true
        flat: true
        padding: 0
        label1.text: i18n("Compression algorithm")
        label2.text: i18n("Choose how to compress the archive contents.")
        label2.wrapMode: Text.Wrap

        ComboBox
        {
            id: _algorithmBox
            Layout.fillWidth: true
            enabled: control.algorithmOptions.length > 0
            model: control.algorithmLabels
            currentIndex: control.algorithmOptions.length > 0 ? 0 : -1

            onActivated:
            {
                control.resetCompressionLevel()
                control.resetEncryption()
                control.checkExistance(_archiveNameField.text, control.destinationUrl, control.currentExtension)
            }
        }
    }

    Maui.SectionItem
    {
        Layout.fillWidth: true
        flat: true
        leftPadding: 0
        rightPadding: 0
        label2.wrapMode: Text.Wrap
        Layout.topMargin: Maui.Style.defaultPadding
        visible: control.currentAlgorithm.levelEnabled === true
        enabled: visible

        FontMetrics
        {
            id: _levelValueMetrics
            font: _levelValueLabel.font
        }

        label1.text: i18n("Compression level")
        label2.text: i18n("Choose how aggressively the archive should be compressed")

        RowLayout
        {
            Layout.fillWidth: true

            Label
            {
                text: i18n("Fast")
                color: Maui.Theme.textColor
            }

            Slider
            {
                id: _levelSlider
                Layout.fillWidth: true
                enabled: control.currentAlgorithm.levelEnabled === true
                from: control.currentAlgorithm.minLevel !== undefined ? control.currentAlgorithm.minLevel : 0
                to: control.currentAlgorithm.maxLevel !== undefined ? control.currentAlgorithm.maxLevel : 9
                stepSize: 1

                Binding on value
                {
                    value: control.compressionLevel
                    restoreMode: Binding.RestoreBindingOrValue
                }

                onMoved:
                {
                    control.compressionLevel = Math.round(value)
                }
            }

            Label
            {
                text: i18n("Maximum")
                color: Maui.Theme.textColor
            }

            Label
            {
                id: _levelValueLabel
                Layout.preferredWidth: _levelValueMetrics.advanceWidth("00")
                text: control.compressionLevel
                color: Maui.Theme.textColor
                horizontalAlignment: Text.AlignRight
            }
        }
    }

    Maui.SectionItem
    {
        Layout.fillWidth: true
        flat: true
        leftPadding: 0
        rightPadding: 0
        enabled: control.encryptionAvailable
        label1.text: i18n("Password protection")
        label2.text: control.encryptionAvailable
                     ? i18n("Encrypt the archive with AES-256")
                     : control.currentFormat.id === "tar"
                       ? i18n("TAR does not provide an encryption layer")
                       : i18n("AES-256 encryption requires 7-Zip")
        label2.wrapMode: Text.Wrap

        template.content: Switch
        {
            id: _passwordSwitch
            enabled: control.encryptionAvailable
            checked: false
            onToggled:
            {
                if(!checked)
                {
                    _passwordField.clear()
                    _confirmPasswordField.clear()
                }
            }
        }
    }

    Maui.TextField
    {
        id: _passwordField
        icon.source: "lock"
        echoMode: TextInput.Password
        passwordMaskDelay: 0
        inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
        Layout.fillWidth: true
        visible: _passwordSwitch.checked
        enabled: visible
        Maui.Controls.title: i18n("Password")
        Maui.Controls.status: text.length > 0 ? Maui.Controls.Normal : Maui.Controls.Negative
        placeholderText: i18n("Enter a password")
    }

    Label
    {
        Layout.fillWidth: true
        visible: _passwordField.visible
        text: _passwordField.text.length > 0 ? i18n("Protect access to the archive contents.") : i18n("Password cannot be empty.")
        font.pointSize: Maui.Style.fontSizes.small
        opacity: 0.6
        color: _passwordField.Maui.Controls.status === Maui.Controls.Negative ? _passwordField.Maui.Theme.negativeBackgroundColor : _passwordField.Maui.Theme.textColor
        wrapMode: Text.NoWrap
        elide: Text.ElideRight
    }

    Maui.TextField
    {
        id: _confirmPasswordField
        icon.source: "lock"
        echoMode: TextInput.Password
        passwordMaskDelay: 0
        inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
        Layout.fillWidth: true
        visible: _passwordSwitch.checked
        enabled: visible
        Maui.Controls.title: i18n("Confirm password")
        Maui.Controls.status: text !== _passwordField.text ? Maui.Controls.Negative : Maui.Controls.Normal
        placeholderText: i18n("Enter the password again")
    }

    Label
    {
        Layout.fillWidth: true
        Layout.bottomMargin: Maui.Style.space.medium
        visible: _confirmPasswordField.visible
        text: _confirmPasswordField.text !== _passwordField.text ? i18n("Passwords do not match.") : i18n("Enter the same password again.")
        font.pointSize: Maui.Style.fontSizes.small
        opacity: 0.6
        color: _confirmPasswordField.Maui.Controls.status === Maui.Controls.Negative ? _confirmPasswordField.Maui.Theme.negativeBackgroundColor : _confirmPasswordField.Maui.Theme.textColor
        wrapMode: Text.NoWrap
        elide: Text.ElideRight
    }

    property Component listDelegate: Maui.ListItemTemplate
    {
        width: ListView.view.width
        height: Maui.Style.rowHeight
        readonly property var fileInfo: FM.FM.getFileInfo(modelData)
        label1.text: fileInfo.label
        label3.text: Maui.Handy.formatSize(fileInfo.size)
        rightLabels.visible: true
        iconVisible: true
        iconSource: fileInfo.icon
        imageSource: fileInfo.thumbnail
        iconSizeHint: Maui.Style.iconSizes.small

        ToolButton
        {
            icon.name: "edit-clear"
            onClicked:
            {
                const remaining = control.urls.slice()
                remaining.splice(index, 1)
                control.urls = remaining
                if (remaining.length === 0)
                    control.close()
            }
        }
    }

    Maui.ListBrowser
    {
        Layout.fillWidth: true
        Layout.bottomMargin: Maui.Style.space.medium
        visible: control.showList && control.urls.length > 0
        clip: true
        implicitHeight: Math.min(contentHeight + topPadding + bottomPadding, Maui.Style.units.gridUnit * 20)
        model: control.urls
        delegate: control.listDelegate
        spacing: Maui.Style.defaultSpacing
        leftPadding: Maui.Style.contentMargins
        rightPadding: Maui.Style.contentMargins
        bottomPadding: Maui.Style.contentMargins
        verticalScrollBarPolicy: ScrollBar.AlwaysOff
        background: Rectangle
        {
            color: Maui.Theme.alternateBackgroundColor
            radius: Maui.Style.radiusV
            border.color: Maui.Theme.highlightColor
        }
    }

    Loader
    {
        id: _destinationDialogLoader
        active: false
        visible: false
    }

    Component
    {
        id: _destinationDialogComponent

        FM.FileDialog
        {
            mode: FM.FileDialog.Open
            singleSelection: true
            currentPath: control.destinationUrl.toString().length > 0 ? control.destinationUrl : FM.FM.homePath()
            browser.settings.onlyDirs: true

            onFinished: (urls) =>
                        {
                            if(urls.length > 0)
                            {
                                control.destinationUrl = control.ensureDestinationUrl(urls[0])
                                control.checkExistance(_archiveNameField.text, control.destinationUrl, control.currentExtension)
                            }
                        }

            onClosed:
            {
                _destinationDialogLoader.active = false
                _destinationDialogLoader.sourceComponent = undefined
            }
        }
    }

    function pickDestination()
    {
        _destinationDialogLoader.active = false
        _destinationDialogLoader.sourceComponent = _destinationDialogComponent
        _destinationDialogLoader.active = true
        _destinationDialogLoader.item.open()
    }

    function checkExistance(name, path, extension)
    {
        control.archiveNameError = ""
        if(!control.hasAvailableAlgorithms || extension.length === 0)
        {
            control.alert(i18n("No supported compression tools were found in PATH."), 2)
            return false
        }

        const destinationPath = control.ensureDestinationUrl(path)

        if(!FM.FM.fileExists(destinationPath))
        {
            control.alert(i18n("Base location does not exist. Try a different location."), 2)
            return false
        }

        if(name.length === 0)
        {
            control.archiveNameError = i18n("Archive name cannot be empty.")
            return false
        }

        const file = control.ensureDestinationUrl(destinationPath.toString().replace(/\/$/, "") + "/" + name + extension)
        const exists = FM.FM.fileExists(file)

        if(exists)
        {
            control.archiveNameError = i18n("Archive already exists. Try with another name.")
            return false
        }

        control.alert("", 0)
        return true
    }

    function compress()
    {
        const password = _passwordSwitch.checked ? _passwordField.text : ""
        _progressDialog.message = _archiveNameField.text + control.currentExtension
        _progressDialog.open()
        _compressor.compressWithOptionsAsync(control.urls, control.destinationUrl, _archiveNameField.text, control.currentAlgorithm, control.compressionLevel, password)
    }

    function clear()
    {
        _archiveNameField.clear()
        control.archiveNameError = ""
        control.resetEncryption()
        control.urls = []
    }

    function displayPath(path)
    {
        const value = path ? path.toString() : ""
        if(value.startsWith("file://"))
            return decodeURIComponent(value.replace(/^file:\/\//, ""))

        return value
    }

    function ensureDestinationUrl(path)
    {
        const value = path ? path.toString().trim() : ""

        if(value.startsWith("/") && !value.startsWith("//"))
            return "file://" + encodeURI(value)

        return value
    }

    function buildFormatOptions(profiles)
    {
        const options = []
        const seen = {}

        for(const profile of profiles)
        {
            const formatId = profile.formatId ? profile.formatId : ""
            if(formatId.length === 0 || seen[formatId])
                continue

            seen[formatId] = true
            options.push({
                id: formatId,
                label: profile.formatLabel ? profile.formatLabel : formatId,
                icon: profile.icon
            })
        }

        return options
    }

    function algorithmsForFormat(profiles, formatId)
    {
        const options = []

        for(const profile of profiles)
        {
            if(profile.formatId === formatId)
                options.push(profile)
        }

        return options
    }

    function validateOptions()
    {
        if(!control.currentAlgorithm.id)
        {
            control.alert(i18n("No compression algorithm is available for this archive format."), 2)
            return false
        }

        if(!_passwordSwitch.checked)
            return true

        if(!control.encryptionAvailable)
        {
            control.alert(i18n("AES-256 encryption is not available for this archive format."), 2)
            return false
        }

        if(_passwordField.text.length === 0)
        {
            control.alert(i18n("Password cannot be empty."), 2)
            return false
        }

        if(_passwordField.text !== _confirmPasswordField.text)
        {
            control.alert(i18n("Passwords do not match."), 2)
            return false
        }

        return true
    }

    function resetCompressionLevel()
    {
        control.compressionLevel = control.currentAlgorithm.defaultLevel !== undefined ? control.currentAlgorithm.defaultLevel : 0
    }

    function resetEncryption()
    {
        _passwordSwitch.checked = false
        _passwordField.clear()
        _confirmPasswordField.clear()
    }

}
