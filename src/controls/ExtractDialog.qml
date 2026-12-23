import QtQuick
import QtCore

import QtQuick.Controls
import QtQuick.Layouts

import org.mauikit.controls as Maui
import org.mauikit.archiver as Arc
import org.mauikit.filebrowsing as FB

/**
 *  org.mauikit.controls.InputDialog
 *  Collects and validates the destination for extracting an archive.
 *
 * The dialog suggests a folder name derived from fileUrl, allows the user to
 * choose a destination directory, and prevents extraction into a missing base
 * directory or an already existing target folder.
 */
Maui.InputDialog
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
    width: parent ? Math.min(implicitWidth, parent.width - leftMargin - rightMargin) : implicitWidth
    height: parent ? Math.min(implicitHeight, parent.height - topMargin - bottomMargin) : implicitHeight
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

    /** The base directory into which the new extraction folder is created. */
    property url destination

    /** The archive to extract. */
    property url fileUrl

    /** An optional preferred extraction-folder name. */
    property string dirName
    readonly property string suggestedDirName: control.defaultDirectoryName(control.fileUrl, control.dirName)
    readonly property string destinationPath: control.ensureDirectoryUrl(control.destination).toString()
    readonly property string targetDirectoryPath: destinationPath.length > 0 ? destinationPath.replace(/\/$/, "") + "/" + _directoryNameField.text.trim() : ""
    readonly property bool dirExists: targetDirectoryPath.length > 0 && FB.FM.fileExists(targetDirectoryPath)

    textEntry.visible: false

    property bool extracting: false
    property bool passwordRequired: false
    property string extractionError: ""

    standardButtons: Dialog.Apply | Dialog.Cancel
    Binding
    {
        target: control
        property: "closePolicy"
        when: control.extracting
        value: Popup.NoAutoClose
    }
    header.enabled: !control.extracting
    footer.enabled: !control.extracting
    contentItem.enabled: !control.extracting

    title: i18n("Extract")
    Component.onCompleted:
    {
        const extractButton = standardButton(Dialog.Apply)
        extractButton.text = i18n("Extract")
        extractButton.enabled = Qt.binding(() => _directoryNameField.text.trim().length > 0
            && (!control.passwordRequired || _passwordField.text.length > 0)
            && !control.dirExists && control.destinationPath.length > 0
            && FB.FM.fileExists(control.destinationPath))
    }
    message: control.extracting ? i18n("Extracting archive…")
        : control.extractionError.length ? control.extractionError
        : control.passwordRequired ? i18n("This archive requires a password.")
        : i18n("Extract this archive into a new folder.")

    onOpened:
    {
        _directoryNameField.text = control.suggestedDirName
        _directoryNameField.forceActiveFocus()
        _directoryNameField.selectAll()
    }

    onExtractionErrorChanged:
    {
        if (control.extractionError.length > 0)
            Maui.App.rootComponent.notify("dialog-error", i18n("Extraction failed"), control.extractionError)
    }

    onApplied:
    {
        const directoryName = _directoryNameField.text.trim()

        if(!control.validate(directoryName))
            return

        control.extracting = true
        control.extractionError = ""
        if (!Arc.StaticArchive.extractAsync(control.fileUrl, control.ensureDirectoryUrl(control.destination),
                                           directoryName, _passwordField.text, control.extractionFinished))
        {
            control.extracting = false
            control.extractionError = i18n("Could not start extraction.")
        }
    }

    function extractionFinished(ok, needsPassword)
    {
        control.extracting = false
        if (ok)
        {
            Maui.App.rootComponent.notify("dialog-information", i18nd("mauikitarchiver", "Extraction complete"), control.displayPath(control.targetDirectoryPath))
            control.accept()
            return
        }

        if (needsPassword)
            control.passwordRequired = true
        else
            control.extractionError = control.passwordRequired
                ? i18n("Extraction failed. Check the password and try again.")
                : i18n("Extraction failed. Check the archive and destination. Encrypted ZIP and 7z archives require 7-Zip.")

        if (control.passwordRequired)
        {
            _passwordField.clear()
            _passwordField.forceActiveFocus()
        }
    }

    onClosed:
    {
        _passwordField.clear()
        control.passwordRequired = false
        control.extractionError = ""
    }

    Maui.ProgressIndicator
    {
        Layout.fillWidth: true
        visible: control.extracting
    }

    Maui.PasswordField
    {
        id: _passwordField
        Layout.fillWidth: true
        visible: control.passwordRequired
        Maui.Controls.title: i18n("Password")
        placeholderText: i18n("Archive password")
        passwordMaskDelay: 0
        inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
    }

    onRejected: close()
    onDestinationChanged: control.updateExistenceAlert()

    Maui.TextField
    {
        id: _directoryNameField
        Layout.fillWidth: true
        Maui.Controls.title: i18n("Folder name")
        Maui.Controls.status: text.trim().length === 0 || control.dirExists ? Maui.Controls.Negative : Maui.Controls.Normal
        placeholderText: i18n("Extraction folder")
        onTextChanged: control.updateExistenceAlert()
    }

    Label
    {
        Layout.fillWidth: true
        text: _directoryNameField.text.trim().length === 0 ? i18n("Folder name can not be empty.")
            : control.dirExists ? i18n("An extraction folder with the same name already exists.")
            : i18n("Name of the new folder for the extracted files.")
        font.pointSize: Maui.Style.fontSizes.small
        opacity: 0.6
        color: _directoryNameField.Maui.Controls.status === Maui.Controls.Negative ? _directoryNameField.Maui.Theme.negativeBackgroundColor : _directoryNameField.Maui.Theme.textColor
        wrapMode: Text.NoWrap
        elide: Text.ElideRight
    }

    Maui.SectionItem
    {
        Layout.fillWidth: true
        flat: true
        leftPadding: 0
        rightPadding: 0
        label1.text: i18n("Destination")
        label2.text: i18n("Choose the folder that will contain the extraction folder.")
        label2.wrapMode: Text.Wrap

        RowLayout
        {
            Layout.fillWidth: true

            Maui.TextField
            {
                id: _destinationField
                Layout.fillWidth: true
                readOnly: true
                text: control.displayPath(control.destination)
            }

            Button
            {
                text: i18n("Browse")
                icon.name: "folder-open"
                onClicked: control.pickDestination()
            }
        }
    }

    Loader
    {
        id: _dialogLoader
        active: false
        visible: false
    }

    Component
    {
        id: _destinationDialogComponent

        FB.FileDialog
        {
            mode: FB.FileDialog.Open
            singleSelection: true
            currentPath: control.destinationPath.length > 0 ? control.destinationPath : FB.FM.homePath()
            browser.settings.onlyDirs: true

            onFinished: (urls) =>
                        {
                            if(urls.length > 0)
                            {
                                control.destination = urls[0]
                            }
                        }

            onClosed:
            {
                _dialogLoader.active = false
                _dialogLoader.sourceComponent = undefined
            }
        }
    }

    function displayPath(path)
    {
        const value = path ? path.toString() : ""
        if(value.startsWith("file://"))
            return decodeURIComponent(value.replace(/^file:\/\//, ""))

        return value
    }

    function archiveName(path)
    {
        const value = control.displayPath(path)
        const parts = value.split("/")
        return parts.length > 0 ? parts[parts.length - 1] : value
    }

    function stripArchiveSuffix(name)
    {
        const suffixes = [
            ".tar.gz",
            ".tar.bz2",
            ".tar.xz",
            ".tar.zst",
            ".tar.lz4",
            ".tar.lzma",
            ".tgz",
            ".tbz2",
            ".txz",
            ".tzst",
            ".zip",
            ".7z",
            ".rar",
            ".tar",
            ".gz",
            ".bz2",
            ".xz",
            ".zst"
        ]

        const lowerName = name.toLowerCase()

        for (const suffix of suffixes)
        {
            if(lowerName.endsWith(suffix))
                return name.slice(0, name.length - suffix.length)
        }

        const lastDot = name.lastIndexOf(".")
        return lastDot > 0 ? name.slice(0, lastDot) : name
    }

    function defaultDirectoryName(path, preferredName)
    {
        const archiveFileName = control.archiveName(path)
        const candidate = preferredName ? preferredName.trim() : ""

        if(candidate.length > 0 && candidate.toLowerCase() !== archiveFileName.toLowerCase())
            return candidate

        const strippedName = control.stripArchiveSuffix(archiveFileName)
        return strippedName.length > 0 ? strippedName : archiveFileName
    }

    onDirExistsChanged:
    {
        control.updateExistenceAlert()
    }

    function ensureDirectoryUrl(path)
    {
        const value = path ? path.toString().trim() : ""

        if(value.startsWith("/") && !value.startsWith("//"))
            return "file://" + encodeURI(value)

        return value
    }

    function pickDestination()
    {
        _dialogLoader.active = false
        _dialogLoader.sourceComponent = _destinationDialogComponent
        _dialogLoader.active = true
        _dialogLoader.item.open()
    }

    function validate(directoryName)
    {
        if(control.destinationPath.length === 0 || !FB.FM.fileExists(control.destinationPath))
        {
            control.alert(i18n("Base location does not exist. Try a different location."), 2)
            return false
        }

        if(directoryName.length === 0)
        {
            control.alert(i18n("Folder name can not be empty."), 2)
            return false
        }

        if(control.dirExists)
        {
            control.alert(i18n("An extraction folder with the same name already exists."), 2)
            return false
        }

        return true
    }

    function updateExistenceAlert()
    {
        const directoryName = _directoryNameField.text.trim()

        if(directoryName.length === 0)
        {
            control.alert("", 0)
            return
        }

        if(control.dirExists)
        {
            control.alert(i18n("An extraction folder with the same name already exists."), 2)
            return
        }

        control.alert("", 0)
    }
}
