#include <QObject>   // the base class of everything that can have signals, slots and a parent

class LapCounter : public QObject
{
    Q_OBJECT   //#macro

public:
    explicit LapCounter(QObject* parent = nullptr);   //#parent

public slots:   //#slots
    void addLap();   //#slots

signals:   //#signals
    void lapsChanged(int laps);   //#signals

private:
    int laps_ = 0;
};
