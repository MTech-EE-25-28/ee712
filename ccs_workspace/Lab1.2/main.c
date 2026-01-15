/*
 * main.c
 * Laboratory Experiment 1.1
 *
 * Created on: Jan 15, 2026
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

//----------------------------------------
// Prototypes
//----------------------------------------
void hardware_init(void);

//---------------------------------------------------------------------------
// main()
//---------------------------------------------------------------------------
void main(void) {
    hardware_init();                         // init hardware via Xware
    while(1)   { // forever loop
        // read inputs from switches
        int8_t in = 0;
        in |= (GPIOPinRead(GPIO_PORTA_BASE, GPIO_PIN_7)) ? 0x80 : 0x00;
        in |= (GPIOPinRead(GPIO_PORTA_BASE, GPIO_PIN_6)) ? 0x40 : 0x00;
        in |= (GPIOPinRead(GPIO_PORTA_BASE, GPIO_PIN_5)) ? 0x20 : 0x00;
        in |= (GPIOPinRead(GPIO_PORTA_BASE, GPIO_PIN_4)) ? 0x10 : 0x00;
        in |= (GPIOPinRead(GPIO_PORTA_BASE, GPIO_PIN_3)) ? 0x08 : 0x00;
        in |= (GPIOPinRead(GPIO_PORTB_BASE, GPIO_PIN_5)) ? 0x04 : 0x00;
        in |= (GPIOPinRead(GPIO_PORTB_BASE, GPIO_PIN_4)) ? 0x02 : 0x00;
        in |= (GPIOPinRead(GPIO_PORTB_BASE, GPIO_PIN_3)) ? 0x01 : 0x00;

        // output to LEDs
        // 00 Out[7:6] <- opcode; Out[5:3] <- Opr1; Out[2:0] <- Opr2;
        // 01 Out[7:6] <- opcode; Out[5:0] <- Opr1 + Opr2;
        // 10 Out[7:6] <- opcode; Out[5:0] <- Opr1 - Opr2;
        // 11 Out[7:6] <- opcode; Out[5:0] <- Opr1 * Opr2;
        int8_t opcode = in >> 6;
        int8_t opr1 = (in >> 3) & 0x07;
        int8_t opr2 = in & 0x07;
        int8_t out = 0;
        
        switch (opcode) {
            case 0: // Pass through: Out[7:6] = opcode, Out[5:3] = Opr1, Out[2:0] = Opr2
                out = in;
                break;
            case 1: // Addition: Out[7:6] = opcode, Out[5:0] = Opr1 + Opr2
                out = (opcode << 6) | ((opr1 + opr2) & 0x3F);
                break;
            case 2: // Subtraction: Out[7:6] = opcode, Out[5:0] = Opr1 - Opr2
                out = (opcode << 6) | ((opr1 - opr2) & 0x3F);
                break;
            case 3: // Multiplication: Out[7:6] = opcode, Out[5:0] = Opr1 * Opr2
                out = (opcode << 6) | ((opr1 * opr2) & 0x3F);
                break;
        }
        
        // Write output to LEDs: Out[4:0] -> PORTE[4:0], Out[7:5] -> PORTD[3:1]
        GPIOPinWrite(GPIO_PORTE_BASE, 0x1F, out & 0x1F);
        GPIOPinWrite(GPIO_PORTD_BASE, 0x0E, (out >> 5) << 1);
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

    // ADD Tiva-C GPIO setup - enables port
    SysCtlPeripheralEnable(SYSCTL_PERIPH_GPIOA);
    SysCtlPeripheralEnable(SYSCTL_PERIPH_GPIOB);
    SysCtlPeripheralEnable(SYSCTL_PERIPH_GPIOD);
    SysCtlPeripheralEnable(SYSCTL_PERIPH_GPIOE);

    GPIOPinTypeGPIOInput(GPIO_PORTA_BASE, GPIO_PIN_7 | GPIO_PIN_6 | GPIO_PIN_5 | GPIO_PIN_4 | GPIO_PIN_3);
    GPIOPinTypeGPIOInput(GPIO_PORTB_BASE, GPIO_PIN_5 | GPIO_PIN_4 | GPIO_PIN_3);

    GPIOPinTypeGPIOOutput(GPIO_PORTE_BASE, GPIO_PIN_0 | GPIO_PIN_1 | GPIO_PIN_2 | GPIO_PIN_3 | GPIO_PIN_4);
    GPIOPinTypeGPIOOutput(GPIO_PORTD_BASE, GPIO_PIN_1|GPIO_PIN_2|GPIO_PIN_3);
    GPIOPadConfigSet(GPIO_PORTA_BASE, GPIO_PIN_7 | GPIO_PIN_6 | GPIO_PIN_5 | GPIO_PIN_4 | GPIO_PIN_3, GPIO_STRENGTH_2MA, GPIO_PIN_TYPE_STD_WPD);
    GPIOPadConfigSet(GPIO_PORTB_BASE, GPIO_PIN_5 | GPIO_PIN_4 | GPIO_PIN_3, GPIO_STRENGTH_2MA, GPIO_PIN_TYPE_STD_WPD);
}
