#include <QApplication>   // the object that runs a Qt program and its event loop
#include <QLabel>         // a piece of text on screen
#include <QPushButton>    // a button
#include <QVBoxLayout>    // stacks widgets from top to bottom
#include <QWidget>        // the base of everything visible; here, the window

int main(int argumentCount, char** arguments)
{
    QApplication application(argumentCount, arguments);   //#app

    QWidget window;   //#window
    QVBoxLayout* layout = new QVBoxLayout(&window);   //#layout
    QLabel* lapLabel = new QLabel("Laps: 0");   //#widgets
    QPushButton* lapButton = new QPushButton("Lap finished");   //#widgets
    layout->addWidget(lapLabel);   //#adopt
    layout->addWidget(lapButton);   //#adopt

    int laps = 0;
    QObject::connect(lapButton, &QPushButton::clicked, lapLabel, [&laps, lapLabel]()   //#connect
    {
        laps = laps + 1;
        lapLabel->setText("Laps: " + QString::number(laps));   //#slot
    });

    window.show();   //#show
    return application.exec();   //#exec
}
