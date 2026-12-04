#include <QApplication>
#include <QOrientationSensor>
#include <QSqlDatabase>
#include <QSslSocket>
#include <QWidget>
#include <inkview.h>
#include <cstddef>

static_assert(offsetof(icanvas, width) == 0 && offsetof(icanvas, height) == 4);
static_assert(offsetof(icanvas, scanline) == 8 && offsetof(icanvas, depth) == 12);
static_assert(offsetof(icanvas, addr) == 32);

int main(int argc, char **argv)
{
    QApplication app(argc, argv);
    QOrientationSensor orientation;
    QWidget window;
    window.resize(320, 240);
    if (!QSqlDatabase::isDriverAvailable("QSQLITE") || !QSslSocket::supportsSsl())
        return 1;
    if (app.arguments().contains("--inkview")) {
        OpenScreen();
        ProcessEventLoopQuick();
        const auto *canvas = GetTaskFramebuffer(GetCurrentTask());
        return canvas && canvas->addr && canvas->width > 0 && canvas->height > 0 ? 0 : 2;
    }
    return 0;
}
