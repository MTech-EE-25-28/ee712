/*
 * main.c
 * Laboratory Experiment 1.1
 *
 * Created on: Jan 15, 2026
 * Author: hari
 */

//------------------------------------------
// TivaWare Header Files
//------------------------------------------
#include <stdint.h>
#include <stdbool.h>

#include "inc/hw_types.h"
#include "inc/hw_memmap.h"
#include "driverlib/sysctl.h"
#include "driverlib/gpio.h"
#include "inc/hw_ints.h"
#include "driverlib/interrupt.h"
#include "driverlib/timer.h"
#include <time.h>


# define LOCK_F (*((volatile unsigned long *)0x40025520))
# define CR_F (*((volatile unsigned long *)0x40025524))

//----------------------------------------
// Prototypes
//----------------------------------------
void hardware_init(void);
void ledToggle(int counter);
void delay(int count);


//---------------------------------------
// Globals
//---------------------------------------
volatile int16_t i16ToggleCount = 0;
volatile int8_t counter = 0;

//---------------------------------------------------------------------------
// main()
//---------------------------------------------------------------------------
void main(void)
{

   hardware_init();                         // init hardware via Xware

   while(1)                                 // forever loop
   {
       if ((GPIOPinRead(GPIO_PORTF_BASE, GPIO_PIN_0) & GPIO_PIN_0) == 0) {
           if (counter <= 2) counter++;
           else counter = 1;
           ledToggle(counter);                         // toggle LED
           delay(6700000);                      // create a delay of 500ms
       } else if ((GPIOPinRead(GPIO_PORTF_BASE, GPIO_PIN_4) & GPIO_PIN_4) == 0) {
           ledToggle(1);
           delay(6700000);
           ledToggle(1);
           delay(2*6700000);
           ledToggle(1);
           delay(4*6700000);
       } else ledToggle(0);

   }

}


//---------------------------------------------------------------------------
// hardware_init()
//
// inits GPIO pins for toggling the LED
//---------------------------------------------------------------------------
void hardware_init(void)
{

    //Set CPU Clock to 40MHz. 400MHz PLL/2 = 200 DIV 5 = 40MHz
    SysCtlClockSet(SYSCTL_SYSDIV_5|SYSCTL_USE_PLL|SYSCTL_XTAL_16MHZ|SYSCTL_OSC_MAIN);

    // ADD Tiva-C GPIO setup - enables port, sets pins 1-3 (RGB) pins for output
    SysCtlPeripheralEnable(SYSCTL_PERIPH_GPIOF);
    GPIOPinTypeGPIOOutput(GPIO_PORTF_BASE, GPIO_PIN_1|GPIO_PIN_2|GPIO_PIN_3);

    // Turn on the LED
    GPIOPinWrite(GPIO_PORTF_BASE, GPIO_PIN_1|GPIO_PIN_2|GPIO_PIN_3, 4);
    LOCK_F = 0x4C4F434B;
    CR_F = GPIO_PIN_0 | GPIO_PIN_4;
    GPIOPinTypeGPIOInput(GPIO_PORTF_BASE, GPIO_PIN_0|GPIO_PIN_4);
    GPIOPadConfigSet(GPIO_PORTF_BASE, GPIO_PIN_0 | GPIO_PIN_4, GPIO_STRENGTH_2MA, GPIO_PIN_TYPE_STD_WPU);
}


//---------------------------------------------------------------------------
// ledToggle()
//
// toggles LED on Tiva-C LaunchPad
//---------------------------------------------------------------------------
void ledToggle(int counter)
{
    // LED values - 2=RED, 4=BLUE, 8=GREEN
    if (counter) {
    if(GPIOPinRead(GPIO_PORTF_BASE, GPIO_PIN_1|GPIO_PIN_2|GPIO_PIN_3))
    {
        GPIOPinWrite(GPIO_PORTF_BASE, GPIO_PIN_1|GPIO_PIN_2|GPIO_PIN_3, 0);
    }
    else
    {
        if (counter == 1) {
            GPIOPinWrite(GPIO_PORTF_BASE, GPIO_PIN_1, 2);
        } else if (counter == 2) {
            GPIOPinWrite(GPIO_PORTF_BASE, GPIO_PIN_2, 4);
        } else {
            GPIOPinWrite(GPIO_PORTF_BASE, GPIO_PIN_3, 8);
        }
    }
    } else {
        GPIOPinWrite(GPIO_PORTF_BASE, GPIO_PIN_1|GPIO_PIN_2|GPIO_PIN_3, 0);
    }
}



//---------------------------------------------------------------------------
// delay()
//
// Creates a 500ms delay via TivaWare fxn
//---------------------------------------------------------------------------
void delay(int count) {
     SysCtlDelay(count);
}



