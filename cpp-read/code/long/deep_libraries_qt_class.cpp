#include <QObject>   // the base class of everything that can have signals, slots and a parent

class LapCounter : public QObject
{
    Q_OBJECT

public:
    explicit LapCounter(QObject* parent = nullptr);

public slots:
    void addLap();

signals:
    void lapsChanged(int laps);

private:
    int laps_ = 0;
};
