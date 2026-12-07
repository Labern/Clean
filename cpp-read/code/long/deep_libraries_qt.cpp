#include <QApplication>   // the object that runs a Qt program and its event loop
#include <QLabel>         // a piece of text on screen
#include <QPushButton>    // a button
#include <QVBoxLayout>    // stacks widgets from top to bottom
#include <QWidget>        // the base of everything visible; here, the window

int main(int argumentCount, char** arguments)
{
    QApplication application(argumentCount, arguments);

    QWidget window;
    QVBoxLayout* layout = new QVBoxLayout(&window);
    QLabel* lapLabel = new QLabel("Laps: 0");
    QPushButton* lapButton = new QPushButton("Lap finished");
    layout->addWidget(lapLabel);
    layout->addWidget(lapButton);

    int laps = 0;
    QObject::connect(lapButton, &QPushButton::clicked, lapLabel, [&laps, lapLabel]()
    {
        laps = laps + 1;
        lapLabel->setText("Laps: " + QString::number(laps));
    });

    window.show();
    return application.exec();
}
