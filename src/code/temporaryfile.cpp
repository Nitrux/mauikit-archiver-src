#include "temporaryfile.h"
#include <QDebug>
#include <QUrl>

TemporaryFile::TemporaryFile(QObject *parent) : QObject(parent)
  ,m_file(new QTemporaryFile(this))
{

}

void TemporaryFile::setData(const QByteArray &data, const QString &fileName)
{
//    m_file->setFileName(fileName);

  if(m_file->open())
{
qDebug() << "trying to write preview data" << fileName;
      m_file->write(data);
      m_file->close();

//      m_file->rename(fileName);
      Q_EMIT fileReady(m_file->fileName());
      qDebug() << "trying to write preview data" << m_file->fileName();


  }
}

QString TemporaryFile::url()
{
    return QUrl::fromLocalFile(m_file->fileName()).toString();
}

bool TemporaryFile::setData(QIODevice *source, const QString &fileName)
{
    Q_UNUSED(fileName)
    if (!source || (!source->isOpen() && !source->open(QIODevice::ReadOnly)) || !m_file->open())
        return false;
    QByteArray chunk(64 * 1024, Qt::Uninitialized);
    for (;;)
    {
        const qint64 read = source->read(chunk.data(), chunk.size());
        if (read < 0)
            return false;
        if (read == 0)
            break;
        qint64 written = 0;
        while (written < read)
        {
            const auto count = m_file->write(chunk.constData() + written, read - written);
            if (count <= 0)
                return false;
            written += count;
        }
    }
    if (!m_file->flush())
        return false;
    m_file->close();
    Q_EMIT fileReady(m_file->fileName());
    return true;
}
