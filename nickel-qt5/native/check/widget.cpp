#include "ui_probe.h"
#include <QtGui/qpa/qplatformintegration.h>
#include <QtSensors/QOrientationSensor>

class ProbeWidget : public QWidget
{
    Q_OBJECT
public:
    ProbeWidget()
    {
        Ui::Probe form;
        form.setupUi(this);
    }

private:
    QOrientationSensor sensor;
};

QWidget *createProbe() { return new ProbeWidget; }
#include "widget.moc"
