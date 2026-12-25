#include <QCoreApplication>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QPluginLoader>

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    if (argc != 4)
        return 2;
    QPluginLoader plugin(QString::fromLocal8Bit(argv[1]));
    if (!plugin.load())
        return 3;
    const QString root = QString::fromLocal8Bit(argv[2]);
    const QDir target(QString::fromLocal8Bit(argv[3]));
    int count = 0;
    QDirIterator it(root, QDir::Files, QDirIterator::Subdirectories);
    while (it.hasNext()) {
        QFile source(it.next());
        const QString out = target.filePath(QDir(root).relativeFilePath(source.fileName()));
        QDir().mkpath(QFileInfo(out).path());
        QFile file(out);
        if (!source.open(QIODevice::ReadOnly) || !file.open(QIODevice::WriteOnly))
            return 4;
        file.write(source.readAll());
        ++count;
    }
    return count > 0 ? 0 : 5;
}
