import QtQuick
import QtQml
import QtQuick.Controls
import QtQuick.Layouts 

import org.mauikit.controls as Maui
import org.mauikit.filebrowsing as FM
import org.mauikit.archiver as Arc


/**
 *  org.mauikit.controls.Page
 *  Browses and manages the contents of an archive.
 *
 * ArchivePage presents the current archive directory, supports filtering and
 * sorting its entries, and exposes controls for navigation, insertion,
 * extraction, and archive creation.
 */
Maui.Page
{
    id: control
    title: _manager.fileName

    /** The URL of the archive displayed by the page. */
    property alias url : _manager.url

    /** The CompressedFile instance that owns the archive state and model. */
    readonly property alias manager : _manager

    showTitle: false

    /** Emitted when the entry at  index is activated. */
    signal itemClicked(int index, var item)

    Arc.CompressedFile
    {
        id: _manager
        onCurrentPathChanged: _search.clear()

        onCompressionFinished: (url, ok) =>
        {
            if(ok)
            {
                Maui.App.rootComponent.notify("dialog-warning", i18nd("mauikitarchiver", "Archive Ready"), i18nd("mauikitarchiver", "The new file is now ready."))
            }else
            {
                Maui.App.rootComponent.notify("dialog-error", i18nd("mauikitarchiver", "Failed"), i18nd("mauikitarchiver", "The archive could not be created."))
            }
        }

        onExtractionFinished: (url, ok) =>
        {
            if(ok)
            {
                Maui.App.rootComponent.notify("dialog-warning", i18nd("mauikitarchiver", "Extraction Ready"), i18nd("mauikitarchiver", "Extraction completed."))
            }else
            {
                Maui.App.rootComponent.notify("dialog-error", i18nd("mauikitarchiver", "Failed"), i18nd("mauikitarchiver", "The extraction has failed."))
            }
        }
    }

    headBar.middleContent: Maui.SearchField
    {
        id: _search
        Layout.maximumWidth: 500
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignCenter
        enabled: _manager.opened

        placeholderText: i18ndp("mauikitarchiver", "Search", "Search %1 files", _manager.model.count );
        onTextChanged: {
            if (text.length)
                _archiveModel.filters = text.split(",")
            else
                _archiveModel.clearFilters()
        }
    }

    headBar.leftContent: [

        Maui.ToolButtonMenu
        {
            icon.name:  "archive-extract"
            icon.width: Maui.Style.iconSizes.small
            icon.height: Maui.Style.iconSizes.small
            layer.enabled: true
            layer.smooth: false
            enabled: _manager.opened

            MenuItem
            {
                text: i18nd("mauikitarchiver", "Extract")
                onTriggered: control.extractArchive(FM.FM.parentDir(control.url))
            }

            MenuItem
            {
                text: i18nd("mauikitarchiver", "Extract to...")
                onTriggered: control.chooseDestination("")
            }
        },

        ToolButton
        {
            icon.name: "archive-insert"
            icon.width: Maui.Style.iconSizes.small
            icon.height: Maui.Style.iconSizes.small
            layer.enabled: true
            layer.smooth: false
            enabled: _manager.opened
            onClicked: control.insertFiles()
        }
    ]

    headBar.rightContent: [

        ToolButton
        {
            icon.name: "go-up"
            icon.width: Maui.Style.iconSizes.small
            icon.height: Maui.Style.iconSizes.small
            layer.enabled: true
            layer.smooth: false
            onClicked: _manager.goUp()
            enabled: _manager.canGoUp
        },

        ToolButton
        {
            icon.name: "folder-root"
            icon.width: Maui.Style.iconSizes.small
            icon.height: Maui.Style.iconSizes.small
            layer.enabled: true
            layer.smooth: false
            onClicked: _manager.goToRoot()
            enabled: _manager.canGoUp
        },

        Maui.ToolButtonMenu
        {
            icon.name: "view-sort"
            icon.width: Maui.Style.iconSizes.small
            icon.height: Maui.Style.iconSizes.small
            layer.enabled: true
            layer.smooth: false

            MenuItem
            {
                autoExclusive: true
                text: i18nd("mauikitarchiver", "Name")
                checkable: true
                checked : _archiveModel.sort === "label"
                onTriggered: _archiveModel.sort = "label"
            }

            MenuItem
            {
                autoExclusive: true
                text: i18nd("mauikitarchiver", "Date")
                checkable: true
                checked : _archiveModel.sort === "date"
                onTriggered: _archiveModel.sort = "date"
            }

            MenuItem
            {
                autoExclusive: true
                text: i18nd("mauikitarchiver", "Size")
                checkable: true
                checked : _archiveModel.sort === "size"
                onTriggered: _archiveModel.sort = "size"
            }
        }
    ]

    Maui.ListBrowser
    {
        id: _browser
        anchors.fill: parent
        model: Maui.BaseModel
        {
            id: _archiveModel
            sort: "label"
            // BaseModel only starts sorting when the order changes.
            sortOrder: Qt.DescendingOrder
            Component.onCompleted: sortOrder = Qt.AscendingOrder
            recursiveFilteringEnabled: true
            sortCaseSensitivity: Qt.CaseInsensitive
            filterRole: "label"
            filterCaseSensitivity: Qt.CaseInsensitive
            list: _manager.model
        }

        holder.visible: _browser.count === 0
        holder.emoji: "archive-insert"
        holder.title: i18nd("mauikitarchiver", "Compress")
        holder.body: i18nd("mauikitarchiver", "Drop files in here to compress them.")

        delegate: Maui.ListBrowserDelegate
        {
            width: ListView.view.width

            label1.text: model.label
            //            label2.text: model.path
            label2.text: Qt.formatDateTime(new Date(model.date), "d MMM yyyy")
            //            label4.text: Maui.Handy.formatSize(model.size)
            iconSource: model.icon

            onClicked:
            {
                _browser.currentIndex = index

                if(Maui.Handy.singleClick)
                {
                    control.itemClicked(index, _browser.model.get(index))
                }

            }

            onDoubleClicked:
            {
                if(!Maui.Handy.singleClick)
                {
                    _browser.currentIndex = index
                   control.itemClicked(index,  _browser.model.get(index))
                }
            }

            onRightClicked:
            {
                _browser.currentIndex = index
                _menu.item = _browser.model.get(index)
                _menu.show()
            }
        }


        Maui.ContextualMenu
        {
            id: _menu

            property var item

            MenuItem
            {
                text: i18nd("mauikitarchiver", "Extract to...")
                icon.name: "archive-extract"
                enabled: !!_menu.item && _menu.item.isdir !== "true"
                onTriggered: control.openItem(_menu.item)
            }

            MenuItem
            {
                text: i18nd("mauikitarchiver", "Delete")
                icon.name: "entry-delete"
            }
        }
    }

    Item
    {
        visible: _dropArea.containsDrag
        anchors.fill: parent

        Rectangle
        {
            anchors.fill: parent
            color: Maui.Theme.backgroundColor
            opacity: 0.8
        }

        Maui.Holder
        {
            anchors.fill: parent
            visible: true
            title: i18nd("mauikitarchiver", "Add here")
            body: i18nd("mauikitarchiver", "Drop files in here to add them to the archive.")
            emoji: "archive-insert"
        }
    }

    DropArea
    {
        id: _dropArea
        anchors.fill: parent

        onDropped:
        {
            if(drop.hasUrls)
            {
                var urls = drop.urls.join(",").split(",")
                console.log("DROP URLS", urls )
                _manager.addFiles(urls, _manager.currentPath);
            }
        }
    }

    FM.FileDialog
    {
        id: _destination
        property string entryPath
        mode: FM.FileDialog.Open
        singleSelection: true
        browser.settings.onlyDirs: true
        onFinished: (urls) => {
            if (!urls.length)
                return
            if (entryPath.length)
                _manager.extractFile(entryPath, urls[0])
            else
                control.extractArchive(urls[0])
        }
    }

    function openItem(item)
    {
        if(item.isdir === "true")
        {
            _manager.openDir(item.path)
        } else {
            control.chooseDestination(item.path)
        }
    }

    function chooseDestination(entryPath)
    {
        _destination.entryPath = entryPath
        _destination.currentPath = FM.FM.parentDir(control.url)
        _destination.open()
    }

    Arc.ExtractDialog
    {
        id: _extractDialog
        fileUrl: control.url
    }

    function extractArchive(destination)
    {
        _extractDialog.destination = destination
        _extractDialog.open()
    }

    function insertFiles()
    {
        _insertDialog.open()
    }

    FM.FileDialog
    {
        id: _insertDialog
        mode: FM.FileDialog.Open
        browser.settings.filterType: FM.FMList.NONE
        onFinished: (paths) => {
            if (selectionBar.count && paths.length && !_manager.addFiles(paths, _manager.currentPath))
                Maui.App.rootComponent.notify("dialog-error", i18nd("mauikitarchiver", "Failed"), _manager.fileName)
        }
    }

    function create(files, path, name, type)
    {
        _manager.compress(files, path, name, type)
    }
}
